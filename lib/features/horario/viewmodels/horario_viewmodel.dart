import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/horario_academico.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/utils/fechas.dart';
import '../../../core/utils/validadores.dart';
import '../../../data/providers.dart';
import '../../../domain/models/academico.dart';
import '../../../domain/models/catalogo.dart';
import '../../../domain/models/usuario.dart';
import '../../../domain/rules/horario_compartido.dart';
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

/// Grupos en cuya lista aparece el alumno y que aún no tiene en su horario
/// (RF-09): la vista de Horario se los sugiere.
final gruposSugeridosProvider = FutureProvider<List<ClaseSugerida>>((
  ref,
) async {
  final cat = await ref.watch(catalogoProvider.future);
  final yo = ref.watch(usuarioActualProvider);
  return [
    for (final g in cat.gruposSugeridosPorLista(yo))
      (
        grupo: g,
        materia: cat.materia(g.materiaId),
        profesor: cat.usuario(g.profesorId),
      ),
  ];
});

typedef ClaseSugerida = ({Grupo grupo, Materia? materia, Usuario? profesor});

/// Estado de cada grupo de un horario compartido en la vista previa (RF-08).
enum EstadoGrupoCompartido { nuevo, yaLoTienes, choca, otroPeriodo }

typedef RevisionGrupoCompartido = ({
  GrupoCompartido grupo,
  EstadoGrupoCompartido estado,
  String detalle,
});

final horarioViewModelProvider = Provider<HorarioViewModel>(
  HorarioViewModel.new,
);

/// CRUD del horario semanal para alumnos y profesores (RF-07, RF-27).
class HorarioViewModel {
  final Ref ref;
  HorarioViewModel(this.ref);

  Usuario get _yo => ref.read(usuarioActualProvider);
  void _refrescar() => ref.read(versionDatosProvider.notifier).incrementar();
  int _consecutivo = 0;
  String _id(String p) =>
      '$p${DateTime.now().microsecondsSinceEpoch}${_consecutivo++}';

  /// Autocompletado: grupo existente con esa clave + materia (RF-07).
  ({Grupo grupo, List<ClaseHorario> clases, Usuario? profesor})?
  buscarExistente(
    Catalogo cat,
    String materiaNombre,
    String grupoClave, {
    String periodo = HorarioAcademico.periodoActual,
  }) {
    final materia = cat.materiaPorNombre(materiaNombre);
    if (materia == null || Validadores.grupo(grupoClave) != null) return null;
    final grupo = cat.buscarGrupo(grupoClave, materia.id, periodo);
    if (grupo == null) return null;
    return (
      grupo: grupo,
      clases: cat.clasesDeGrupo(grupo.id),
      profesor: cat.usuario(grupo.profesorId),
    );
  }

  /// Agrega una clase al horario. Si el grupo ya existe, el alumno solo se
  /// inscribe (y hereda su salón); si no existe se crea.
  Future<void> agregarSesiones(List<CapturaClase> sesiones) async {
    if (sesiones.isEmpty) {
      throw const AppException('Agrega al menos una sesión.');
    }

    final primera = sesiones.first;
    final cat = await ref.read(catalogoProvider.future);
    final yo = _yo;

    final existente = buscarExistente(
      cat,
      primera.materiaNombre,
      primera.grupoClave,
      periodo: primera.periodo,
    );

    if (existente != null &&
        existente.grupo.profesorId != yo.id &&
        existente.grupo.creadoPor != yo.id) {
      throw const AppException(
        'Este grupo ya existe. Agrega su horario registrado.',
      );
    }

    final ocupados = [for (final c in cat.clasesDe(yo)) _ocupado(c)];

    for (final s in sesiones) {
      final errorGrupo = Validadores.grupo(s.grupoClave);
      if (errorGrupo != null) {
        throw AppException(errorGrupo);
      }

      final errorSalon = Validadores.salon(s.salon);
      if (errorSalon != null) {
        throw AppException(errorSalon);
      }

      _validarRango(s.horaInicio, s.horaFin);

      final choque = _choque(ocupados, s.diaSemana, s.horaInicio, s.horaFin);

      if (choque != null) {
        throw AppException('Choca con $choque.');
      }

      ocupados.add((
        dia: s.diaSemana,
        inicio: s.horaInicio,
        fin: s.horaFin,
        materia: s.materiaNombre,
      ));
    }

    for (final s in sesiones) {
      await agregar(s);
    }
  }

  Future<void> agregar(CapturaClase c) async {
    final yo = _yo;
    final cat = await ref.read(catalogoProvider.future);
    final errorGrupo = Validadores.grupo(c.grupoClave);
    if (errorGrupo != null) throw AppException(errorGrupo);
    if (c.materiaNombre.trim().isEmpty)
      throw const AppException('Escribe la materia.');
    _validarRango(c.horaInicio, c.horaFin);

    var materia = cat.materiaPorNombre(c.materiaNombre);
    if (materia == null) {
      materia = Materia(
        id: _id('M'),
        nombre: c.materiaNombre.trim(),
        clave: '',
      );
      await ref.read(materiaRepoProvider).guardar(materia);
    }
    final clave = c.grupoClave.trim().toUpperCase();
    var grupo = cat.buscarGrupo(clave, materia.id, c.periodo);
    final yaInscrito =
        grupo != null &&
        (yo.esAlumno
            ? cat.alumnosDeGrupo(grupo.id).contains(yo.id)
            : grupo.profesorId == yo.id);
    if (yaInscrito &&
        cat.clasesDeGrupo(grupo.id).any((s) => s.diaSemana == c.diaSemana)) {
      throw const AppException(
        'Ya tienes esa materia ese día. Edita la clase existente.',
      );
    }

    _validarChoque(
      cat,
      yo,
      c.diaSemana,
      c.horaInicio,
      c.horaFin,
      ignorarGrupoId: grupo?.id,
    );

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
    if (!sesionesGrupo.any(
      (s) => s.diaSemana == c.diaSemana && s.horaInicio == c.horaInicio,
    )) {
      await ref
          .read(claseRepoProvider)
          .guardar(
            ClaseHorario(
              id: _id('H'),
              grupoId: grupo.id,
              diaSemana: c.diaSemana,
              horaInicio: c.horaInicio,
              horaFin: c.horaFin,
              salon: c.salon.trim(),
              esLaboratorio: c.esLaboratorio,
            ),
          );
    }
    if (yo.esAlumno) {
      await ref
          .read(inscripcionRepoProvider)
          .guardar(Inscripcion.de(yo.id, grupo.id));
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
    await ref
        .read(inscripcionRepoProvider)
        .guardar(Inscripcion.de(yo.id, grupo.id));
    _refrescar();
  }

  /// Edita día, horario o salón de una sesión.
  Future<void> editar(
    ClaseVista vista, {
    required int diaSemana,
    required String horaInicio,
    required String horaFin,
    required String salon,
    required bool esLaboratorio,
  }) async {
    final yo = _yo;
    final cat = await ref.read(catalogoProvider.future);
    if (!puedeEditar(vista, yo)) {
      throw const AppException(
        'Solo el profesor del grupo o quien lo registró puede editarlo.',
      );
    }
    _validarRango(horaInicio, horaFin);
    _validarChoque(
      cat,
      yo,
      diaSemana,
      horaInicio,
      horaFin,
      ignorarClaseId: vista.clase.id,
    );
    await ref
        .read(claseRepoProvider)
        .guardar(
          vista.clase.copyWith(
            diaSemana: diaSemana,
            horaInicio: horaInicio,
            horaFin: horaFin,
            salon: salon.trim(),
            esLaboratorio: esLaboratorio,
          ),
        );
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
      await ref
          .read(inscripcionRepoProvider)
          .eliminar(Inscripcion.de(yo.id, vista.grupo.id).id);
    } else {
      await ref.read(claseRepoProvider).eliminar(vista.clase.id);
    }
    _refrescar();
  }

  void _validarRango(String inicio, String fin) {
    final i = Fechas.minutos(inicio);
    final f = Fechas.minutos(fin);
    if (f <= i)
      throw const AppException('La hora de fin debe ser posterior al inicio.');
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
    final c = _choque(
      [
        for (final c in cat.clasesDe(yo))
          if (c.grupo.id != ignorarGrupoId && c.clase.id != ignorarClaseId)
            _ocupado(c),
      ],
      dia,
      inicio,
      fin,
    );
    if (c != null) throw AppException('Choca con $c.');
  }

  static _Ocupado _ocupado(ClaseVista c) => (
    dia: c.clase.diaSemana,
    inicio: c.clase.horaInicio,
    fin: c.clase.horaFin,
    materia: c.materia.nombre,
  );

  /// Descripción de la clase con la que choca el rango, o null.
  static String? _choque(
    List<_Ocupado> ocupados,
    int dia,
    String inicio,
    String fin,
  ) {
    final i = Fechas.minutos(inicio);
    final f = Fechas.minutos(fin);
    for (final o in ocupados) {
      if (o.dia == dia &&
          Fechas.traslapan(
            i,
            f,
            Fechas.minutos(o.inicio),
            Fechas.minutos(o.fin),
          )) {
        return '${o.materia} (${HorarioAcademico.nombreDia(o.dia)} ${o.inicio}-${o.fin})';
      }
    }
    return null;
  }

  // ------------------------------------------------- horario compartido (RF-08)
  /// Contenido del QR con el horario del usuario actual.
  Future<String> qrDeMiHorario() async {
    final cat = await ref.read(catalogoProvider.future);
    final yo = _yo;
    final clases = cat.clasesDe(yo);
    if (clases.isEmpty)
      throw const AppException(
        'Tu horario está vacío: agrega tus clases primero.',
      );
    final contenido = HorarioQr.codificar(
      HorarioQr.desdeClases(yo.nombreMostrar, clases),
    );
    if (contenido.length > HorarioQr.maxCaracteres) {
      throw const AppException(
        'Tu horario tiene demasiadas clases para un solo QR.',
      );
    }
    return contenido;
  }

  /// Grupo del catálogo que corresponde al compartido (mismo id, o misma
  /// clave + materia + periodo si se registró por separado).
  Grupo? _resolver(Catalogo cat, GrupoCompartido g) {
    final porId = cat.grupo(g.grupoId);
    if (porId != null) return porId;
    final materia = cat.materiaPorNombre(g.materia);
    return materia == null
        ? null
        : cat.buscarGrupo(g.clave, materia.id, g.periodo);
  }

  /// Vista previa: qué grupos se agregarían, cuáles ya tiene el alumno y
  /// cuáles chocan con su horario.
  List<RevisionGrupoCompartido> revisarCompartido(
    Catalogo cat,
    HorarioCompartido h,
  ) {
    final yo = _yo;
    final ocupados = [for (final c in cat.clasesDe(yo)) _ocupado(c)];
    return [
      for (final g in h.grupos)
        () {
          final existente = _resolver(cat, g);
          if (existente != null &&
              cat.alumnosDeGrupo(existente.id).contains(yo.id)) {
            return (
              grupo: g,
              estado: EstadoGrupoCompartido.yaLoTienes,
              detalle: 'Ya está en tu horario',
            );
          }
          if (g.periodo.isNotEmpty &&
              g.periodo != HorarioAcademico.periodoActual) {
            return (
              grupo: g,
              estado: EstadoGrupoCompartido.otroPeriodo,
              detalle: 'Es del periodo ${g.periodo}',
            );
          }
          for (final s in g.sesiones) {
            final choque = _choque(ocupados, s.dia, s.inicio, s.fin);
            if (choque != null) {
              return (
                grupo: g,
                estado: EstadoGrupoCompartido.choca,
                detalle: 'Choca con $choque',
              );
            }
          }
          return (
            grupo: g,
            estado: EstadoGrupoCompartido.nuevo,
            detalle: existente != null
                ? 'Te inscribes al grupo registrado'
                : 'Se registra el grupo con sus salones',
          );
        }(),
    ];
  }

  /// Agrega a mi horario los grupos elegidos del horario compartido. Valida
  /// otra vez choques (también entre los grupos elegidos). Solo alumnos.
  Future<int> importarCompartido(List<GrupoCompartido> seleccion) async {
    final yo = _yo;
    if (!yo.esAlumno) {
      throw const AppException(
        'Solo los alumnos pueden importar un horario compartido.',
      );
    }
    if (seleccion.isEmpty)
      throw const AppException('Elige al menos una materia.');
    final cat = await ref.read(catalogoProvider.future);
    final ocupados = [for (final c in cat.clasesDe(yo)) _ocupado(c)];
    final materiasNuevas = <String, Materia>{};
    var agregados = 0;

    for (final g in seleccion) {
      final errorGrupo = Validadores.grupo(g.clave);
      if (errorGrupo != null) throw AppException('${g.materia}: $errorGrupo');
      final existente = _resolver(cat, g);
      if (existente != null && cat.alumnosDeGrupo(existente.id).contains(yo.id))
        continue;
      final sesiones = existente == null
          ? g.sesiones
          : [
              for (final s in cat.clasesDeGrupo(existente.id))
                (
                  dia: s.diaSemana,
                  inicio: s.horaInicio,
                  fin: s.horaFin,
                  salon: s.salon,
                  laboratorio: s.esLaboratorio,
                ),
            ];
      for (final s in sesiones) {
        _validarRango(s.inicio, s.fin);
        final choque = _choque(ocupados, s.dia, s.inicio, s.fin);
        if (choque != null)
          throw AppException('${g.materia} choca con $choque.');
      }

      var grupo = existente;
      if (grupo == null) {
        final materia =
            cat.materiaPorNombre(g.materia) ??
            materiasNuevas.putIfAbsent(
              g.materia.trim().toLowerCase(),
              () => Materia(id: _id('M'), nombre: g.materia.trim(), clave: ''),
            );
        if (cat.materia(materia.id) == null)
          await ref.read(materiaRepoProvider).guardar(materia);
        final profesor = cat.usuario(g.profesorId);
        grupo = Grupo(
          id: _id('G'),
          clave: g.clave,
          materiaId: materia.id,
          periodo: g.periodo.isEmpty
              ? HorarioAcademico.periodoActual
              : g.periodo,
          profesorId: profesor != null && profesor.atiendeCitas
              ? profesor.id
              : null,
          carrera: CarreraX.desdeLetra(g.clave[1]),
          semestre: int.tryParse(g.clave[0]),
          creadoPor: yo.id,
        );
        await ref.read(grupoRepoProvider).guardar(grupo);
        await ref.read(claseRepoProvider).guardarVarios([
          for (final s in g.sesiones)
            ClaseHorario(
              id: _id('H'),
              grupoId: grupo.id,
              diaSemana: s.dia,
              horaInicio: s.inicio,
              horaFin: s.fin,
              salon: s.salon,
              esLaboratorio: s.laboratorio,
            ),
        ]);
      }
      await ref
          .read(inscripcionRepoProvider)
          .guardar(Inscripcion.de(yo.id, grupo.id));
      ocupados.addAll([
        for (final s in sesiones)
          (dia: s.dia, inicio: s.inicio, fin: s.fin, materia: g.materia),
      ]);
      agregados++;
    }
    _refrescar();
    return agregados;
  }
}

typedef _Ocupado = ({int dia, String inicio, String fin, String materia});

/// Moderación de salones (RF-10): cambia el salón de todas las sesiones de
/// un grupo; el cambio se refleja en el horario de todos.
final moderacionViewModelProvider = Provider<ModeracionViewModel>(
  ModeracionViewModel.new,
);

class ModeracionViewModel {
  final Ref ref;
  ModeracionViewModel(this.ref);

  Future<void> corregirSalon(
    Grupo grupo, {
    required String salon,
    required bool esLaboratorio,
  }) async {
    final error = Validadores.salon(salon);
    if (error != null) throw AppException(error);
    final cat = await ref.read(catalogoProvider.future);
    final sesiones = cat
        .clasesDeGrupo(grupo.id)
        .map(
          (c) => c.copyWith(salon: salon.trim(), esLaboratorio: esLaboratorio),
        )
        .toList();
    if (sesiones.isEmpty)
      throw const AppException('El grupo no tiene sesiones registradas.');
    await ref.read(claseRepoProvider).guardarVarios(sesiones);
    ref.read(versionDatosProvider.notifier).incrementar();
  }

  Future<void> moverEdificio(Edificio e, double x, double y) async {
    await ref
        .read(edificioRepoProvider)
        .guardar(e.copyWith(x: x.clamp(0, 1), y: y.clamp(0, 1)));
    ref.read(versionDatosProvider.notifier).incrementar();
  }
}
