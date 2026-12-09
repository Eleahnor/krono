import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/horario_academico.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/utils/fechas.dart';
import '../../../core/utils/validadores.dart';
import '../../../data/providers.dart';
import '../../../domain/models/academico.dart';
import '../../../domain/models/catalogo.dart';
import '../../../domain/models/usuario.dart';
import '../../auth/viewmodels/sesion_viewmodel.dart';

/// Datos del formulario de captura de clase (RF-07).
class CapturaClase {
  final String materiaNombre;
  final String grupoClave;
  final int diaSemana;
  final String horaInicio;
  final String horaFin;
  final String salon;
  final bool esLaboratorio;
  final String periodo;
  final String? profesorId;

  const CapturaClase({
    required this.materiaNombre,
    required this.grupoClave,
    required this.diaSemana,
    required this.horaInicio,
    required this.horaFin,
    required this.salon,
    required this.esLaboratorio,
    this.periodo = HorarioAcademico.periodoActual,
    this.profesorId,
  });
}

/// Clases del usuario actual (vista semanal).
final misClasesProvider = FutureProvider<List<ClaseVista>>((ref) async {
  final cat = await ref.watch(catalogoProvider.future);
  final yo = ref.watch(usuarioActualProvider);
  return cat.clasesDe(yo);
});

final horarioViewModelProvider = Provider<HorarioViewModel>(HorarioViewModel.new);

/// CRUD del horario semanal para alumnos y profesores (RF-07, RF-27).
class HorarioViewModel {
  final Ref ref;
  HorarioViewModel(this.ref);

  Usuario get _yo => ref.read(usuarioActualProvider);
  void _refrescar() => ref.read(versionDatosProvider.notifier).incrementar();
  String _id(String p) => '$p${DateTime.now().microsecondsSinceEpoch}';

  /// Autocompletado: grupo existente con esa clave + materia (RF-07).
  ({Grupo grupo, List<ClaseHorario> clases, Usuario? profesor})? buscarExistente(
    Catalogo cat,
    String materiaNombre,
    String grupoClave, {
    String periodo = HorarioAcademico.periodoActual,
  }) {
    final materia = cat.materiaPorNombre(materiaNombre);
    if (materia == null || Validadores.grupo(grupoClave) != null) return null;
    final grupo = cat.buscarGrupo(grupoClave, materia.id, periodo);
    if (grupo == null) return null;
    return (grupo: grupo, clases: cat.clasesDeGrupo(grupo.id), profesor: cat.usuario(grupo.profesorId));
  }

  /// Agrega una clase al horario. Si el grupo ya existe, el alumno solo se
  /// inscribe (y hereda su salón); si no existe se crea.
  Future<void> agregar(CapturaClase c) async {
    final yo = _yo;
    final cat = await ref.read(catalogoProvider.future);
    final errorGrupo = Validadores.grupo(c.grupoClave);
    if (errorGrupo != null) throw AppException(errorGrupo);
    if (c.materiaNombre.trim().isEmpty) throw const AppException('Escribe la materia.');
    _validarRango(c.horaInicio, c.horaFin);

    var materia = cat.materiaPorNombre(c.materiaNombre);
    if (materia == null) {
      materia = Materia(id: _id('M'), nombre: c.materiaNombre.trim(), clave: '');
      await ref.read(materiaRepoProvider).guardar(materia);
    }
    final clave = c.grupoClave.trim().toUpperCase();
    var grupo = cat.buscarGrupo(clave, materia.id, c.periodo);
    final yaInscrito = grupo != null &&
        (yo.esAlumno ? cat.alumnosDeGrupo(grupo.id).contains(yo.id) : grupo.profesorId == yo.id);
    if (yaInscrito && cat.clasesDeGrupo(grupo.id).any((s) => s.diaSemana == c.diaSemana)) {
      throw const AppException('Ya tienes esa materia ese día. Edita la clase existente.');
    }

    _validarChoque(cat, yo, c.diaSemana, c.horaInicio, c.horaFin,
        ignorarGrupoId: grupo?.id);

    if (grupo == null) {
      grupo = Grupo(
        id: _id('G'),
        clave: clave,
        materiaId: materia.id,
        periodo: c.periodo,
        profesorId: yo.atiendeCitas ? yo.id : c.profesorId,
        carrera: CarreraX.desdeLetra(clave[1]),
        semestre: int.tryParse(clave[0]),
        creadoPor: yo.id,
      );
      await ref.read(grupoRepoProvider).guardar(grupo);
    } else if (yo.atiendeCitas && grupo.profesorId == null) {
      grupo = grupo.copyWith(profesorId: yo.id);
      await ref.read(grupoRepoProvider).guardar(grupo);
    }

    final sesionesGrupo = cat.clasesDeGrupo(grupo.id);
    if (!sesionesGrupo.any((s) => s.diaSemana == c.diaSemana && s.horaInicio == c.horaInicio)) {
      await ref.read(claseRepoProvider).guardar(ClaseHorario(
            id: _id('H'),
            grupoId: grupo.id,
            diaSemana: c.diaSemana,
            horaInicio: c.horaInicio,
            horaFin: c.horaFin,
            salon: c.salon.trim(),
            esLaboratorio: c.esLaboratorio,
          ));
    }
    if (yo.esAlumno) {
      await ref.read(inscripcionRepoProvider).guardar(Inscripcion.de(yo.id, grupo.id));
    }
    _refrescar();
  }

  /// El alumno se inscribe a un grupo existente y hereda sus sesiones y
  /// salones (autocompletado de RF-07).
  Future<void> inscribirse(Grupo grupo) async {
    final yo = _yo;
    final cat = await ref.read(catalogoProvider.future);
    if (cat.alumnosDeGrupo(grupo.id).contains(yo.id)) {
      throw const AppException('Ya tienes este grupo en tu horario.');
    }
    for (final s in cat.clasesDeGrupo(grupo.id)) {
      _validarChoque(cat, yo, s.diaSemana, s.horaInicio, s.horaFin);
    }
    await ref.read(inscripcionRepoProvider).guardar(Inscripcion.de(yo.id, grupo.id));
    _refrescar();
  }

  /// Edita día, horario o salón de una sesión.
  Future<void> editar(ClaseVista vista, {
    required int diaSemana,
    required String horaInicio,
    required String horaFin,
    required String salon,
    required bool esLaboratorio,
  }) async {
    final yo = _yo;
    final cat = await ref.read(catalogoProvider.future);
    if (!puedeEditar(vista, yo)) {
      throw const AppException('Solo el profesor del grupo o quien lo registró puede editarlo.');
    }
    _validarRango(horaInicio, horaFin);
    _validarChoque(cat, yo, diaSemana, horaInicio, horaFin, ignorarClaseId: vista.clase.id);
    await ref.read(claseRepoProvider).guardar(vista.clase.copyWith(
          diaSemana: diaSemana,
          horaInicio: horaInicio,
          horaFin: horaFin,
          salon: salon.trim(),
          esLaboratorio: esLaboratorio,
        ));
    _refrescar();
  }

  bool puedeEditar(ClaseVista vista, Usuario yo) =>
      vista.grupo.profesorId == yo.id ||
      vista.grupo.creadoPor == yo.id ||
      yo.rol == Rol.moderador;

  /// Elimina la materia del horario: el alumno se da de baja; el profesor
  /// borra la sesión.
  Future<void> eliminar(ClaseVista vista) async {
    final yo = _yo;
    if (yo.esAlumno) {
      await ref.read(inscripcionRepoProvider).eliminar(Inscripcion.de(yo.id, vista.grupo.id).id);
    } else {
      await ref.read(claseRepoProvider).eliminar(vista.clase.id);
    }
    _refrescar();
  }

  void _validarRango(String inicio, String fin) {
    final i = Fechas.minutos(inicio);
    final f = Fechas.minutos(fin);
    if (f <= i) throw const AppException('La hora de fin debe ser posterior al inicio.');
    if (i < HorarioAcademico.inicioJornada || f > HorarioAcademico.finJornada) {
      throw const AppException('Las clases son entre 07:00 y 21:30.');
    }
  }

  void _validarChoque(
    Catalogo cat,
    Usuario yo,
    int dia,
    String inicio,
    String fin, {
    String? ignorarGrupoId,
    String? ignorarClaseId,
  }) {
    final i = Fechas.minutos(inicio);
    final f = Fechas.minutos(fin);
    for (final c in cat.clasesDe(yo)) {
      if (c.grupo.id == ignorarGrupoId || c.clase.id == ignorarClaseId) continue;
      if (c.clase.diaSemana == dia &&
          Fechas.traslapan(i, f, Fechas.minutos(c.clase.horaInicio), Fechas.minutos(c.clase.horaFin))) {
        throw AppException('Choca con ${c.materia.nombre} (${c.clase.horaInicio}-${c.clase.horaFin}).');
      }
    }
  }
}

/// Moderación de salones (RF-10): cambia el salón de todas las sesiones de
/// un grupo; el cambio se refleja en el horario de todos.
final moderacionViewModelProvider = Provider<ModeracionViewModel>(ModeracionViewModel.new);

class ModeracionViewModel {
  final Ref ref;
  ModeracionViewModel(this.ref);

  Future<void> corregirSalon(Grupo grupo, {required String salon, required bool esLaboratorio}) async {
    final error = Validadores.salon(salon);
    if (error != null) throw AppException(error);
    final cat = await ref.read(catalogoProvider.future);
    final sesiones = cat
        .clasesDeGrupo(grupo.id)
        .map((c) => c.copyWith(salon: salon.trim(), esLaboratorio: esLaboratorio))
        .toList();
    if (sesiones.isEmpty) throw const AppException('El grupo no tiene sesiones registradas.');
    await ref.read(claseRepoProvider).guardarVarios(sesiones);
    ref.read(versionDatosProvider.notifier).incrementar();
  }

  Future<void> moverEdificio(Edificio e, double x, double y) async {
    await ref.read(edificioRepoProvider).guardar(e.copyWith(x: x.clamp(0, 1), y: y.clamp(0, 1)));
    ref.read(versionDatosProvider.notifier).incrementar();
  }
}
