import 'package:csv/csv.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/horario_academico.dart';
import '../../../core/errors/app_exception.dart';
import '../../../data/providers.dart';
import '../../../domain/models/catalogo.dart';
import '../../../domain/models/trabajo_terminal.dart';
import '../../../domain/models/usuario.dart';
import '../../../domain/rules/reglas_tt.dart';
import '../../auth/viewmodels/sesion_viewmodel.dart';

/// TT visibles: la CATT ve todos; los demás, solo en los que participan.
final misTTProvider = FutureProvider<List<TrabajoTerminal>>((ref) async {
  final cat = await ref.watch(catalogoProvider.future);
  final yo = ref.watch(usuarioActualProvider);
  final lista = yo.rol == Rol.catt ? cat.trabajosTerminales : cat.ttsDe(yo.id);
  return [...lista]..sort((a, b) => a.folio.compareTo(b.folio));
});

/// Fila editable de una importación masiva (RF-13, RNF-13).
class FilaImportacionTT {
  final int linea;
  String folio;
  String titulo;
  String etapa;
  String integrantes;
  String directores;
  String sinodales;
  String seguimiento;
  bool incluir = true;

  FilaImportacionTT({
    required this.linea,
    this.folio = '',
    this.titulo = '',
    this.etapa = 'TT1',
    this.integrantes = '',
    this.directores = '',
    this.sinodales = '',
    this.seguimiento = '',
  });

  static List<String> _lista(String texto) =>
      texto.split(RegExp(r'[;|/]')).map((s) => s.trim()).where((s) => s.isNotEmpty).toList();

  /// Convierte la fila a un TT; devuelve los errores encontrados.
  ({TrabajoTerminal? tt, List<String> errores}) resolver(Catalogo cat, {String? creadoPor}) {
    final errores = <String>[];
    final alumnos = <String>[];
    for (final b in _lista(integrantes)) {
      final a = cat.alumnoPorBoleta(b);
      a == null ? errores.add('Alumno $b no registrado') : alumnos.add(a.id);
    }
    List<String> profes(String texto, String rol) {
      final ids = <String>[];
      for (final referencia in _lista(texto)) {
        final p = cat.profesorPorReferencia(referencia);
        if (p == null) {
          errores.add('$rol "$referencia" no encontrado');
        } else {
          ids.add(p.id);
        }
      }
      return ids;
    }
    final dirs = profes(directores, 'Director');
    final sins = profes(sinodales, 'Sinodal');
    final seg = profes(seguimiento, 'Seguimiento');
    final etapaTT = EtapaTTX.desdeTexto(etapa);
    if (etapaTT == null) errores.add('Etapa inválida (TT1, TT2 o TTR)');
    if (seg.length > 1) errores.add('Solo un profesor de seguimiento');
    if (errores.isNotEmpty || etapaTT == null) return (tt: null, errores: errores);
    final existente = cat.trabajosTerminales.where((t) => t.folio == folio.trim()).firstOrNull;
    final tt = TrabajoTerminal(
      id: existente?.id ?? 'TT_${folio.trim()}',
      folio: folio.trim(),
      titulo: titulo.trim(),
      etapa: etapaTT,
      periodo: HorarioAcademico.periodoActual,
      alumnoIds: alumnos,
      directorIds: dirs,
      sinodalIds: sins,
      seguimientoId: seg.firstOrNull,
      responsableId: alumnos.firstOrNull,
      creadoPor: creadoPor,
    );
    try {
      ReglasTT.validarCompleto(tt);
    } on AppException catch (e) {
      errores.add(e.mensaje);
    }
    return (tt: errores.isEmpty ? tt : null, errores: errores);
  }
}

final ttViewModelProvider = Provider<TTViewModel>(TTViewModel.new);

class TTViewModel {
  final Ref ref;
  TTViewModel(this.ref);

  static const columnas = [
    'folio',
    'titulo',
    'etapa',
    'integrantes',
    'directores',
    'sinodales',
    'seguimiento',
  ];

  /// Alta o edición manual (RF-14). Los profesores pueden dejar sinodales o
  /// seguimiento pendientes; la CATT debe capturarlo completo.
  Future<void> guardar(TrabajoTerminal tt) async {
    final yo = ref.read(usuarioActualProvider);
    final cat = await ref.read(catalogoProvider.future);
    if (yo.rol == Rol.catt) {
      ReglasTT.validarCompleto(tt);
    } else {
      ReglasTT.validarParcial(tt);
      if (!tt.profesores.contains(yo.id)) {
        throw const AppException('Debes participar en el TT con algún rol.');
      }
    }
    final duplicado = cat.trabajosTerminales.any((t) => t.folio == tt.folio && t.id != tt.id);
    if (duplicado) throw const AppException('Ya existe un TT con ese folio.');
    await ref.read(ttRepoProvider).guardar(tt);
    ref.read(versionDatosProvider.notifier).incrementar();
  }

  Future<void> eliminar(TrabajoTerminal tt) async {
    if (ref.read(usuarioActualProvider).rol != Rol.catt) {
      throw const AppException('Solo la CATT puede eliminar un Trabajo Terminal.');
    }
    await ref.read(ttRepoProvider).eliminar(tt.id);
    ref.read(versionDatosProvider.notifier).incrementar();
  }

  /// Lee un CSV de la CATT y devuelve filas editables (vista previa).
  List<FilaImportacionTT> leerCsv(String contenido) {
    final filas = csv.decode(contenido.replaceFirst('﻿', ''));
    if (filas.isEmpty) throw const AppException('El archivo está vacío.');
    final encabezado = filas.first.map((c) => c.toString().trim().toLowerCase()).toList();
    final faltan = columnas.where((c) => !encabezado.contains(c)).toList();
    if (faltan.isNotEmpty) {
      throw AppException('Faltan columnas: ${faltan.join(', ')}.');
    }
    String valor(List<dynamic> fila, String col) {
      final i = encabezado.indexOf(col);
      return i < fila.length ? fila[i].toString().trim() : '';
    }

    return [
      for (final (i, fila) in filas.skip(1).indexed)
        if (fila.any((c) => c.toString().trim().isNotEmpty))
          FilaImportacionTT(
            linea: i + 2,
            folio: valor(fila, 'folio'),
            titulo: valor(fila, 'titulo'),
            etapa: valor(fila, 'etapa'),
            integrantes: valor(fila, 'integrantes'),
            directores: valor(fila, 'directores'),
            sinodales: valor(fila, 'sinodales'),
            seguimiento: valor(fila, 'seguimiento'),
          ),
    ];
  }

  /// Escribe en la base solo las filas válidas marcadas (RNF-13).
  Future<int> importar(List<FilaImportacionTT> filas) async {
    final yo = ref.read(usuarioActualProvider);
    final cat = await ref.read(catalogoProvider.future);
    final validos = <TrabajoTerminal>[];
    for (final f in filas.where((f) => f.incluir)) {
      final r = f.resolver(cat, creadoPor: yo.id);
      if (r.tt != null) validos.add(r.tt!);
    }
    if (validos.isEmpty) throw const AppException('No hay filas válidas para importar.');
    await ref.read(ttRepoProvider).guardarVarios(validos);
    ref.read(versionDatosProvider.notifier).incrementar();
    return validos.length;
  }
}
