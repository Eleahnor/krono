import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/utils/validadores.dart';
import '../../../data/importacion/lector_archivos.dart';
import '../../../data/providers.dart';
import '../../../domain/models/academico.dart';
import '../../../domain/models/catalogo.dart';
import '../../../domain/models/usuario.dart';
import '../../../domain/rules/reglas_lista_grupo.dart';
import '../../auth/viewmodels/sesion_viewmodel.dart';

/// Grupo del profesor con el resumen de su lista.
typedef ResumenLista = ({Grupo grupo, Materia? materia, int enLista, int conCuenta});

/// Alumno de la lista con su cuenta (si ya se registró con esa boleta).
typedef AlumnoListaVista = ({AlumnoLista alumno, Usuario? cuenta, bool enHorario});

/// Grupos del profesor actual con el conteo de su lista (RF-09).
final misListasProvider = FutureProvider<List<ResumenLista>>((ref) async {
  final cat = await ref.watch(catalogoProvider.future);
  final yo = ref.watch(usuarioActualProvider);
  final grupos = cat.gruposDeProfesor(yo.id)
    ..sort((a, b) {
      final m = (cat.materia(a.materiaId)?.nombre ?? '').compareTo(cat.materia(b.materiaId)?.nombre ?? '');
      return m != 0 ? m : a.clave.compareTo(b.clave);
    });
  return [
    for (final g in grupos)
      (
        grupo: g,
        materia: cat.materia(g.materiaId),
        enLista: cat.listaDeGrupo(g.id).length,
        conCuenta: cat.listaDeGrupo(g.id).where((a) => cat.alumnoPorBoleta(a.boleta) != null).length,
      ),
  ];
});

/// Lista de un grupo con el estado de cada alumno.
final listaDeGrupoProvider = FutureProvider.family<List<AlumnoListaVista>, String>((ref, grupoId) async {
  final cat = await ref.watch(catalogoProvider.future);
  final inscritos = cat.alumnosDeGrupo(grupoId).toSet();
  AlumnoListaVista vista(AlumnoLista a) {
    final cuenta = cat.alumnoPorBoleta(a.boleta);
    return (alumno: a, cuenta: cuenta, enHorario: cuenta != null && inscritos.contains(cuenta.id));
  }

  return [for (final a in cat.listaDeGrupo(grupoId)) vista(a)];
});

final listasViewModelProvider = Provider<ListasViewModel>(ListasViewModel.new);

/// Listas de grupo del profesor (RF-09): importar con vista previa editable
/// (RNF-13), capturar a mano, corregir y borrar.
class ListasViewModel {
  final Ref ref;
  ListasViewModel(this.ref);

  void _refrescar() => ref.read(versionDatosProvider.notifier).incrementar();

  /// Solo el profesor del grupo (RLS hace la misma validación en el servidor).
  void _exigirProfesor(Grupo grupo) {
    if (grupo.profesorId != ref.read(usuarioActualProvider).id) {
      throw const AppException('Solo el profesor del grupo puede modificar su lista.');
    }
  }

  // ----------------------------------------------------------------- lectura
  Future<List<FilaListaGrupo>> leerArchivo(Uint8List bytes, String nombre) async {
    final filas = switch (await LectorArchivos.leer(bytes, nombre)) {
      TablaImportada(:final filas) => ReglasListaGrupo.desdeTabla(filas),
      TextoImportado(:final texto) => ReglasListaGrupo.desdeTexto(texto),
    };
    return _noVacia(filas);
  }

  /// Texto pegado: celdas copiadas de Excel, CSV o renglones sueltos.
  List<FilaListaGrupo> leerTexto(String texto) {
    final tabular = texto.contains('\t') || texto.toLowerCase().contains('boleta');
    return _noVacia(tabular
        ? ReglasListaGrupo.desdeTabla(LectorArchivos.tablaDesdeTexto(texto))
        : ReglasListaGrupo.desdeTexto(texto));
  }

  List<FilaListaGrupo> _noVacia(List<FilaListaGrupo> filas) {
    if (filas.isEmpty) {
      throw const AppException(
        'No encontramos boletas en el archivo. Revisa que tenga una columna "boleta" '
        'o un alumno por renglón.',
      );
    }
    return filas;
  }

  // --------------------------------------------------------------- escritura
  /// Guarda las filas válidas marcadas; si la boleta ya estaba en la lista se
  /// actualiza su nombre. Devuelve cuántas se guardaron.
  Future<int> guardar(Grupo grupo, List<FilaListaGrupo> filas) async {
    _exigirProfesor(grupo);
    final revision = ReglasListaGrupo.revisar(filas, claveGrupo: grupo.clave);
    final yo = ref.read(usuarioActualProvider);
    final validas = [
      for (final f in filas)
        if (f.incluir && revision[f]!.isEmpty)
          AlumnoLista.de(grupoId: grupo.id, boleta: f.boleta, nombre: f.nombre, creadoPor: yo.id),
    ];
    if (validas.isEmpty) throw const AppException('No hay alumnos válidos para guardar.');
    await ref.read(listaGrupoRepoProvider).guardarVarios(validas);
    _refrescar();
    return validas.length;
  }

  /// Captura manual de un alumno.
  Future<void> agregar(Grupo grupo, {required String boleta, required String nombre}) async {
    _exigirProfesor(grupo);
    final error = Validadores.boleta(boleta) ?? Validadores.requerido(nombre, 'El nombre');
    if (error != null) throw AppException(error);
    final cat = await ref.read(catalogoProvider.future);
    final nuevo = AlumnoLista.de(
      grupoId: grupo.id,
      boleta: boleta,
      nombre: nombre,
      creadoPor: ref.read(usuarioActualProvider).id,
    );
    if (cat.listaDeGrupo(grupo.id).any((a) => a.id == nuevo.id)) {
      throw const AppException('Esa boleta ya está en la lista.');
    }
    await ref.read(listaGrupoRepoProvider).guardar(nuevo);
    _refrescar();
  }

  /// Corrige el nombre o la boleta de un alumno de la lista.
  Future<void> editar(Grupo grupo, AlumnoLista anterior, {required String boleta, required String nombre}) async {
    _exigirProfesor(grupo);
    final error = Validadores.boleta(boleta) ?? Validadores.requerido(nombre, 'El nombre');
    if (error != null) throw AppException(error);
    final nuevo = AlumnoLista.de(grupoId: grupo.id, boleta: boleta, nombre: nombre, creadoPor: anterior.creadoPor);
    final repo = ref.read(listaGrupoRepoProvider);
    if (nuevo.id != anterior.id) {
      final cat = await ref.read(catalogoProvider.future);
      if (cat.listaDeGrupo(grupo.id).any((a) => a.id == nuevo.id)) {
        throw const AppException('Esa boleta ya está en la lista.');
      }
      await repo.guardar(nuevo);
      await repo.eliminar(anterior.id);
    } else {
      await repo.guardar(nuevo);
    }
    _refrescar();
  }

  Future<void> eliminar(Grupo grupo, AlumnoLista alumno) async {
    _exigirProfesor(grupo);
    await ref.read(listaGrupoRepoProvider).eliminar(alumno.id);
    _refrescar();
  }

  Future<void> vaciar(Grupo grupo) async {
    _exigirProfesor(grupo);
    final cat = await ref.read(catalogoProvider.future);
    final repo = ref.read(listaGrupoRepoProvider);
    for (final a in cat.listaDeGrupo(grupo.id)) {
      await repo.eliminar(a.id);
    }
    _refrescar();
  }

  /// ¿La boleta ya estaba en la lista? (la vista previa lo indica).
  static bool yaEnLista(Catalogo cat, Grupo grupo, FilaListaGrupo f) =>
      cat.listaDeGrupo(grupo.id).any((a) => a.boleta == f.boleta.trim().toUpperCase());
}
