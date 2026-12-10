import '../../core/constants/horario_academico.dart';
import '../../domain/models/academico.dart';
import '../../domain/models/cita.dart';
import '../../domain/models/social.dart';
import '../../domain/models/trabajo_terminal.dart';
import '../../domain/models/usuario.dart';
import '../local/local_store.dart';
import '../repositories/repositorios_impl.dart';

/// Datos de demostración para el modo sin backend.
///
/// Contraseña de todas las cuentas: `escomeet123`.
class SeedData {
  const SeedData._();

  static const version = 'seed_v4';

  /// Carga los datos iniciales la primera vez (o al cambiar de versión).
  static Future<void> cargarSiHaceFalta(LocalStore local, {DateTime? ahora}) async {
    if (await local.meta('seed') == version) return;
    final ref = ahora ?? DateTime.now();
    Future<void> poner<T>(Coleccion<T> col, List<T> items) => local.guardarVarios(
          col.nombre,
          {for (final i in items) col.idDe(i): col.toJson(i)},
        );
    await poner(Coleccion.perfiles, usuarios);
    await poner(Coleccion.materias, materias);
    await poner(Coleccion.grupos, grupos);
    await poner(Coleccion.clases, clases);
    await poner(Coleccion.inscripciones, inscripciones);
    await poner(Coleccion.franjas, franjas);
    await poner(Coleccion.trabajosTerminales, trabajosTerminales);
    await poner(Coleccion.amistades, amistades);
    await poner(Coleccion.equipos, equipos);
    await poner(Coleccion.edificios, edificios);
    await poner(Coleccion.listasGrupo, listas);
    await poner(Coleccion.citas, citas(ref));
    await local.guardarMeta('seed', version);
  }

  // ---------------------------------------------------------------- usuarios
  static final usuarios = <Usuario>[
    const Usuario(
      id: 'A1',
      nombre: 'Ana García',
      apodo: 'Anita',
      identificador: '2023630001',
      rol: Rol.alumno,
      correo: 'ana.garcia@gmail.com',
      correoInstitucional: 'agarcia@alumno.ipn.mx',
      genero: Genero.femenino,
      carrera: Carrera.isc,
      semestre: 7,
      tutorId: 'P4',
    ),
    const Usuario(
      id: 'A2',
      nombre: 'Luis Pérez',
      apodo: 'Lucho',
      identificador: '2023630002',
      rol: Rol.alumno,
      turno: Turno.vespertino,
      trabaja: true,
      horarioLaboral: 'L-S 18:00-22:00',
      mostrarSituacionLaboral: true,
      correo: 'luis.perez@gmail.com',
      genero: Genero.masculino,
      carrera: Carrera.isc,
      semestre: 7,
    ),
    const Usuario(
      id: 'A3',
      nombre: 'Sofía Ruiz',
      identificador: '2024630003',
      rol: Rol.alumno,
      turno: Turno.mixto,
      correo: 'sofia.ruiz@gmail.com',
      genero: Genero.femenino,
      carrera: Carrera.isc,
      semestre: 2,
    ),
    const Usuario(
      id: 'A4',
      nombre: 'Valeria Mendoza',
      apodo: 'Vale',
      identificador: '2023630004',
      rol: Rol.alumno,
      correo: 'valeria.mendoza@gmail.com',
      genero: Genero.femenino,
      carrera: Carrera.lcd,
      semestre: 7,
    ),
    const Usuario(
      id: 'A5',
      nombre: 'Diego Hernández',
      identificador: '2022630005',
      rol: Rol.alumno,
      turno: Turno.vespertino,
      trabaja: true,
      horarioLaboral: 'L-V 18:30-22:00',
      correo: 'diego.hdz@gmail.com',
      genero: Genero.masculino,
      carrera: Carrera.iia,
      semestre: 5,
      tutorId: 'P4',
    ),
    const Usuario(
      id: 'A6',
      nombre: 'Camila Flores',
      identificador: 'DAE63A0042',
      rol: Rol.alumno,
      turno: Turno.mixto,
      correo: 'camila.flores@gmail.com',
      genero: Genero.femenino,
      carrera: Carrera.lcd,
      semestre: 7,
    ),
    const Usuario(
      id: 'P1',
      nombre: 'Ramírez',
      identificador: '10001',
      rol: Rol.profesor,
      correoInstitucional: 'jramirez@ipn.mx',
      genero: Genero.masculino,
      cubiculo: '1215',
      anticipacionHoras: 24,
    ),
    const Usuario(
      id: 'P2',
      nombre: 'Torres',
      identificador: '10002',
      rol: Rol.profesor,
      turno: Turno.vespertino,
      correoInstitucional: 'mtorres@ipn.mx',
      genero: Genero.femenino,
      cubiculo: '2110',
      estadoProfesor: EstadoProfesor.enClase,
      anticipacionHoras: 12,
    ),
    const Usuario(
      id: 'P3',
      nombre: 'Sánchez',
      identificador: '10003',
      rol: Rol.profesor,
      turno: Turno.mixto,
      correoInstitucional: 'asanchez@ipn.mx',
      cubiculo: '3205',
      anticipacionHoras: 48,
    ),
    const Usuario(
      id: 'P4',
      nombre: 'Ortega',
      identificador: '10004',
      rol: Rol.profesor,
      correoInstitucional: 'lortega@ipn.mx',
      genero: Genero.femenino,
      cubiculo: 'Edificio de Gobierno, 1er piso',
      esTutor: true,
      anticipacionHoras: 24,
    ),
    const Usuario(
      id: 'P5',
      nombre: 'Vega',
      identificador: '10005',
      rol: Rol.profesor,
      turno: Turno.vespertino,
      correoInstitucional: 'rvega@ipn.mx',
      genero: Genero.masculino,
      cubiculo: '4115',
      estadoProfesor: EstadoProfesor.fuera,
    ),
    const Usuario(
      id: 'X1',
      nombre: 'Laura Campos',
      identificador: '',
      rol: Rol.directorExterno,
      correo: 'laura.campos@empresa.mx',
      genero: Genero.femenino,
      anticipacionHoras: 48,
    ),
    const Usuario(
      id: 'C1',
      nombre: 'Coordinación CATT',
      identificador: '20001',
      rol: Rol.catt,
      correoInstitucional: 'catt.escom@ipn.mx',
    ),
    const Usuario(
      id: 'M1',
      nombre: 'Moderación de Espacios',
      identificador: '20002',
      rol: Rol.moderador,
      correoInstitucional: 'espacios.escom@ipn.mx',
    ),
  ];

  // ---------------------------------------------------------------- materias
  static const materias = <Materia>[
    Materia(id: 'M1', nombre: 'Cálculo', clave: 'ISC-101'),
    Materia(id: 'M2', nombre: 'Física', clave: 'ISC-102'),
    Materia(id: 'M3', nombre: 'Programación Orientada a Objetos', clave: 'ISC-201'),
    Materia(id: 'M4', nombre: 'Química', clave: 'ISC-103'),
    Materia(id: 'M5', nombre: 'Ética y Legislación', clave: 'ISC-104'),
    Materia(id: 'M6', nombre: 'Estadística Descriptiva', clave: 'LCD-101'),
    Materia(id: 'M7', nombre: 'Programación para Ciencia de Datos', clave: 'LCD-201'),
    Materia(id: 'M8', nombre: 'Fundamentos de Ciencia de Datos', clave: 'LCD-102'),
    Materia(id: 'M9', nombre: 'Fundamentos de Inteligencia Artificial', clave: 'IIA-301'),
    Materia(id: 'M10', nombre: 'Algoritmos Bioinspirados', clave: 'IIA-302'),
    Materia(id: 'M11', nombre: 'Aprendizaje Automático', clave: 'IIA-401'),
    Materia(id: 'M12', nombre: 'Bases de Datos', clave: 'LCD-301'),
  ];

  // ---------------------------------------------------------------- grupos
  static const _periodo = HorarioAcademico.periodoActual;

  static const grupos = <Grupo>[
    Grupo(id: 'G1', clave: '1CM1', materiaId: 'M1', profesorId: 'P1', periodo: _periodo, carrera: Carrera.isc, semestre: 1),
    Grupo(id: 'G2', clave: '1CV2', materiaId: 'M1', profesorId: 'P2', periodo: _periodo, carrera: Carrera.isc, semestre: 1),
    Grupo(id: 'G3', clave: '2CM1', materiaId: 'M3', profesorId: 'P1', periodo: _periodo, carrera: Carrera.isc, semestre: 2),
    Grupo(id: 'G4', clave: '2CM2', materiaId: 'M2', profesorId: 'P2', periodo: _periodo, carrera: Carrera.isc, semestre: 2),
    Grupo(id: 'G5', clave: '2CV3', materiaId: 'M4', profesorId: 'P3', periodo: _periodo, carrera: Carrera.isc, semestre: 2),
    Grupo(id: 'G6', clave: '1CM3', materiaId: 'M5', profesorId: 'P3', periodo: _periodo, carrera: Carrera.isc, semestre: 1),
    Grupo(id: 'G7', clave: '1AM1', materiaId: 'M6', profesorId: 'P1', periodo: _periodo, carrera: Carrera.lcd, semestre: 1),
    Grupo(id: 'G8', clave: '2AM1', materiaId: 'M7', profesorId: 'P2', periodo: _periodo, carrera: Carrera.lcd, semestre: 2),
    Grupo(id: 'G9', clave: '1AM2', materiaId: 'M8', profesorId: 'P3', periodo: _periodo, carrera: Carrera.lcd, semestre: 1),
    Grupo(id: 'G10', clave: '3BM1', materiaId: 'M9', profesorId: 'P1', periodo: _periodo, carrera: Carrera.iia, semestre: 3),
    Grupo(id: 'G11', clave: '3BM2', materiaId: 'M10', profesorId: 'P2', periodo: _periodo, carrera: Carrera.iia, semestre: 3),
    Grupo(id: 'G12', clave: '4BV1', materiaId: 'M11', profesorId: 'P3', periodo: _periodo, carrera: Carrera.iia, semestre: 4),
    Grupo(id: 'G13', clave: '3AM1', materiaId: 'M12', profesorId: 'P1', periodo: _periodo, carrera: Carrera.lcd, semestre: 3),
  ];

  /// (día, inicio, salón, laboratorio) por grupo. Bloques de 90 min.
  static const _sesiones = <String, List<(int, String, String, bool)>>{
    'G1': [(1, '07:00', '1001', false), (4, '07:00', '1001', false)],
    'G2': [(2, '07:00', '2001', false), (5, '07:00', '2001', false)],
    'G3': [(1, '08:30', 'Lab 1', true), (4, '08:30', 'Lab 1', true)],
    'G4': [(3, '07:00', '3101', false)],
    'G5': [(4, '12:00', 'Lab 3', true)],
    'G6': [(1, '10:30', '1203', false), (4, '10:30', '1203', false)],
    'G7': [(2, '08:30', '2102', false), (5, '08:30', '2102', false)],
    'G8': [(3, '08:30', 'Lab 2', true)],
    'G9': [(4, '08:30', '4101', false)],
    'G10': [(2, '10:30', '1202', false), (5, '10:30', '1202', false)],
    'G11': [(3, '10:30', '3202', false)],
    'G12': [(5, '07:00', 'Lab 4', true)],
    'G13': [(4, '10:30', '2210', false)],
  };

  static final clases = <ClaseHorario>[
    for (final entrada in _sesiones.entries)
      for (final (i, s) in entrada.value.indexed)
        ClaseHorario(
          id: 'H${entrada.key}_$i',
          grupoId: entrada.key,
          diaSemana: s.$1,
          horaInicio: s.$2,
          horaFin: HorarioAcademico.bloques.firstWhere((b) => b.$1 == s.$2).$2,
          salon: s.$3,
          esLaboratorio: s.$4,
        ),
  ];

  static const _inscritos = <String, List<String>>{
    'A1': ['G1', 'G3', 'G4', 'G6'],
    'A2': ['G2', 'G3', 'G5', 'G6'],
    'A3': ['G1', 'G4', 'G5', 'G6'],
    'A4': ['G7', 'G8', 'G9', 'G13'],
    'A5': ['G10', 'G11', 'G12'],
    'A6': ['G7', 'G8', 'G9'],
  };

  static final inscripciones = <Inscripcion>[
    for (final e in _inscritos.entries)
      for (final g in e.value) Inscripcion.de(e.key, g),
  ];

  // ------------------------------------------------------- listas (RF-09)
  /// Listas que subió el profesor Ramírez (P1). Ana y Sofía ya tienen 1CM1 en
  /// su horario; Camila aparece en 3AM1 sin tenerlo y la app se lo sugiere.
  /// Los demás alumnos aún no tienen cuenta.
  static final listas = <AlumnoLista>[
    for (final (grupo, boleta, nombre) in const [
      ('G1', '2023630001', 'Ana García'),
      ('G1', '2024630003', 'Sofía Ruiz'),
      ('G1', '2024630101', 'Mariana López Díaz'),
      ('G1', '2024630102', 'Jorge Castillo Reyes'),
      ('G1', '2024630103', 'Fernanda Ortiz Luna'),
      ('G13', '2023630004', 'Valeria Mendoza'),
      ('G13', 'DAE63A0042', 'Camila Flores'),
      ('G13', '2022630110', 'Ricardo Navarro Gil'),
    ])
      AlumnoLista.de(grupoId: grupo, boleta: boleta, nombre: nombre, creadoPor: 'P1'),
  ];

  // ---------------------------------------------------------------- franjas
  static const franjas = <Franja>[
    Franja(id: 'F1', profesorId: 'P1', diaSemana: 1, horaInicio: '12:00', horaFin: '14:00', lugar: '1215'),
    Franja(id: 'F2', profesorId: 'P1', diaSemana: 3, horaInicio: '12:00', horaFin: '14:00', lugar: '1215'),
    Franja(id: 'F3', profesorId: 'P2', diaSemana: 2, horaInicio: '13:00', horaFin: '15:00', lugar: '2110'),
    Franja(id: 'F4', profesorId: 'P2', diaSemana: 4, horaInicio: '16:00', horaFin: '18:00', lugar: '2110'),
    Franja(id: 'F5', profesorId: 'P3', diaSemana: 3, horaInicio: '15:00', horaFin: '17:00', lugar: '3205'),
    Franja(id: 'F6', profesorId: 'P3', diaSemana: 5, horaInicio: '12:00', horaFin: '13:30', lugar: '3205'),
    Franja(id: 'F7', profesorId: 'P4', diaSemana: 1, horaInicio: '16:00', horaFin: '18:00', lugar: 'Gobierno'),
    Franja(id: 'F8', profesorId: 'P4', diaSemana: 4, horaInicio: '13:00', horaFin: '15:00', lugar: 'Gobierno'),
    Franja(id: 'F9', profesorId: 'P5', diaSemana: 2, horaInicio: '16:30', horaFin: '18:00', lugar: '4115'),
    Franja(id: 'F10', profesorId: 'X1', diaSemana: 5, horaInicio: '17:00', horaFin: '19:00', lugar: 'Videollamada'),
  ];

  // ---------------------------------------------------------------- TT
  static const trabajosTerminales = <TrabajoTerminal>[
    TrabajoTerminal(
      id: 'TT1',
      folio: '2026-B045',
      titulo: 'ESCOMeet: planificador de asesorías para ESCOM',
      etapa: EtapaTT.tt1,
      periodo: _periodo,
      alumnoIds: ['A1', 'A2'],
      directorIds: ['P1', 'X1'],
      sinodalIds: ['P2', 'P3', 'P5'],
      seguimientoId: 'P4',
      responsableId: 'A1',
      creadoPor: 'C1',
    ),
    TrabajoTerminal(
      id: 'TT2',
      folio: '2026-A012',
      titulo: 'Detección de anomalías en consumo eléctrico con series de tiempo',
      etapa: EtapaTT.tt2,
      periodo: _periodo,
      alumnoIds: ['A4', 'A6'],
      directorIds: ['P3'],
      sinodalIds: ['P1', 'P2', 'P4'],
      seguimientoId: 'P5',
      responsableId: 'A4',
      creadoPor: 'C1',
    ),
  ];

  // ---------------------------------------------------------------- social
  static const amistades = <Amistad>[
    Amistad(id: 'AM1', deId: 'A1', paraId: 'A2', estado: EstadoAmistad.aceptada),
    Amistad(id: 'AM2', deId: 'A1', paraId: 'A3', estado: EstadoAmistad.aceptada),
    Amistad(id: 'AM3', deId: 'A4', paraId: 'A6', estado: EstadoAmistad.aceptada),
    Amistad(id: 'AM4', deId: 'A5', paraId: 'A1'),
  ];

  static const equipos = <Equipo>[
    Equipo(id: 'EQ1', nombre: 'Equipo Límite', materiaId: 'M1', liderId: 'A1', integranteIds: ['A1', 'A3']),
  ];

  // ---------------------------------------------------------------- croquis
  /// Coordenadas relativas (0..1) del pin de cada edificio en el plano
  /// vectorial (`features/croquis/plano_escom.dart`).
  static const edificios = <Edificio>[
    Edificio(id: 'E1', nombre: 'Edificio 1', x: 0.575, y: 0.310),
    Edificio(id: 'E2', nombre: 'Edificio 2', x: 0.574, y: 0.858),
    Edificio(id: 'E3', nombre: 'Edificio 3', x: 0.325, y: 0.310),
    Edificio(id: 'E4', nombre: 'Edificio 4', x: 0.324, y: 0.858),
    Edificio(id: 'E5', nombre: 'Edificio 5', x: 0.137, y: 0.585),
    Edificio(id: 'LAB', nombre: 'Edificio de Laboratorios', x: 0.391, y: 0.585),
    Edificio(id: 'GOB', nombre: 'Edificio de Gobierno', x: 0.759, y: 0.584, pisos: 2),
    Edificio(id: 'AUD', nombre: 'Auditorio', x: 0.888, y: 0.585, pisos: 1),
    Edificio(id: 'CAF', nombre: 'Cafetería', x: 0.057, y: 0.109, pisos: 1),
  ];

  // ---------------------------------------------------------------- citas
  static DateTime _proximo(DateTime ahora, int dia, int hora, int minuto, {int semanas = 0}) {
    var f = DateTime(ahora.year, ahora.month, ahora.day, hora, minuto);
    while (f.weekday != dia || !f.isAfter(ahora.add(const Duration(days: 2)))) {
      f = DateTime(f.year, f.month, f.day + 1, hora, minuto);
    }
    return f.add(Duration(days: 7 * semanas));
  }

  static List<Cita> citas(DateTime ahora) {
    Cita cita(
      String id,
      String alumno,
      String profesor,
      DateTime fecha, {
      String? grupo,
      String? tt,
      List<String>? alumnos,
      PropositoCita proposito = PropositoCita.asesoriaPersonal,
      ContextoCita contexto = ContextoCita.clase,
      EstadoCita estado = EstadoCita.pendiente,
      String motivo = '',
      String? lugar,
      String? respuesta,
      DateTime? propuesta,
      String? propuestaDe,
      List<CierreCita> cierres = const [],
    }) =>
        Cita(
          id: id,
          solicitanteId: alumno,
          alumnoIds: alumnos ?? [alumno],
          profesorId: profesor,
          fechaHora: fecha,
          proposito: proposito,
          contexto: contexto,
          grupoId: grupo,
          ttId: tt,
          motivo: motivo,
          lugar: lugar,
          estado: estado,
          respuesta: respuesta,
          propuestaFecha: propuesta,
          propuestaDeId: propuestaDe,
          cierres: cierres,
          creadaEn: ahora.subtract(const Duration(days: 3)),
          actualizadaEn: ahora.subtract(const Duration(days: 1)),
        );

    final ayer = DateTime(ahora.year, ahora.month, ahora.day - 1, 12, 30);
    final haceDosSemanas = DateTime(ahora.year, ahora.month, ahora.day - 14, 16, 0);
    return [
      cita('C1', 'A1', 'P1', _proximo(ahora, 1, 12, 0),
          grupo: 'G1', motivo: 'Dudas de integrales impropias', lugar: '1215'),
      cita('C2', 'A2', 'P1', _proximo(ahora, 3, 12, 30),
          grupo: 'G3', estado: EstadoCita.aceptada, motivo: 'Revisión de proyecto final',
          lugar: '1215', respuesta: 'Trae tu código en USB.'),
      cita('C3', 'A4', 'P1', _proximo(ahora, 3, 13, 0),
          grupo: 'G7', estado: EstadoCita.aceptada, motivo: 'Análisis estadístico', lugar: '1215'),
      cita('C4', 'A5', 'P2', _proximo(ahora, 2, 13, 30),
          grupo: 'G11', motivo: 'Dudas de algoritmos genéticos', lugar: '2110'),
      cita('C5', 'A6', 'P3', _proximo(ahora, 5, 12, 0),
          grupo: 'G9', estado: EstadoCita.aceptada, motivo: 'Asesoría de proyecto', lugar: '3205'),
      cita('C6', 'A1', 'P4', haceDosSemanas,
          tt: 'TT1', alumnos: ['A1', 'A2'], proposito: PropositoCita.revisionTT,
          contexto: ContextoCita.equipoTT, estado: EstadoCita.finalizada,
          motivo: 'Avance del capítulo 2', lugar: 'Gobierno',
          cierres: [
            CierreCita(usuarioId: 'P4', realizada: true, lugarRespetado: true, duracionAdecuada: true, fecha: haceDosSemanas.add(const Duration(hours: 1))),
            CierreCita(usuarioId: 'A1', realizada: true, lugarRespetado: true, duracionAdecuada: true, fecha: haceDosSemanas.add(const Duration(hours: 2))),
          ]),
      cita('C7', 'A1', 'P1', ayer,
          grupo: 'G3', estado: EstadoCita.aceptada, motivo: 'Dudas de herencia y polimorfismo',
          lugar: '1215'),
      cita('C8', 'A3', 'P2', _proximo(ahora, 2, 14, 0),
          grupo: 'G4', estado: EstadoCita.reagendada, motivo: 'Repaso de cinemática',
          lugar: '2110', propuesta: _proximo(ahora, 4, 16, 30), propuestaDe: 'P2',
          respuesta: 'Ese día tengo junta; ¿te parece el jueves?'),
      cita('C9', 'A1', 'P4', _proximo(ahora, 1, 16, 0),
          tt: 'TT1', alumnos: ['A1', 'A2'], proposito: PropositoCita.revisionTT,
          contexto: ContextoCita.equipoTT, estado: EstadoCita.aceptada,
          motivo: 'Revisión de arquitectura MVVM', lugar: 'Gobierno'),
    ];
  }
}
