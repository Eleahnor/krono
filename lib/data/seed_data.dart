// lib/data/seed_data.dart
import '../core/constants/horario_academico.dart';
import '../models/usuario.dart';
import '../models/materia.dart';
import '../models/grupo.dart';
import '../models/clase_horario.dart';
import '../models/cita.dart';
import '../models/amistad.dart';

class SeedData {
  // ---------- VALIDACIÓN DE INVARIANTES ----------
  /// Regla: toda boleta / nº de empleado es numérico de 10 dígitos.
  static final RegExp _boletaReg = RegExp(r'^\d{10}$');

  static void _validarBoleta(String boleta, String contexto) {
    assert(
      _boletaReg.hasMatch(boleta),
      'Boleta inválida ($contexto): "$boleta" — debe ser numérica de 10 dígitos.',
    );
  }

  static void _validarUnicidad(List<Usuario> usuarios) {
    final vistas = <String>{};
    for (final u in usuarios) {
      _validarBoleta(u.boleta, 'usuario ${u.id}');
      assert(
        vistas.add(u.boleta),
        'Boleta duplicada: ${u.boleta} (usuario ${u.id})',
      );
    }
  }

  static void _validarHorarios() {
    for (final grupo in grupos) {
      final clase = horariosPorGrupo[grupo.id]!;
      assert(
        HorarioAcademico.esBloqueValido(clase.horaInicio, clase.horaFin),
        'Horario fuera de los bloques permitidos: ${grupo.id}',
      );
      assert(
        RegExp(r'^[1-4][0-2](0[1-9]|1[0-9]|20)$').hasMatch(grupo.salon),
        'Código de salón inválido en ${grupo.id}: ${grupo.salon}',
      );
    }
    for (final usuario in usuarios.where((u) => u.rol == Rol.alumno)) {
      assert(usuario.carrera != null, 'Falta carrera para ${usuario.id}');
      assert(
        usuario.semestre != null &&
            usuario.semestre! >= 1 &&
            usuario.semestre! <= 12,
        'Semestre inválido para ${usuario.id}',
      );
    }
  }

  // ---------- USUARIOS ----------
  static final usuarios = <Usuario>[
    // Alumnos (boleta de 10 dígitos numéricos)
    Usuario(
      id: 'A1',
      nombre: 'Ana García',
      apodo: 'Anita',
      boleta: '2023000001',
      rol: Rol.alumno,
      turno: Turno.matutino,
      trabaja: false,
      correo: 'ana@krono.mx',
      genero: Genero.femenino,
      carrera: Carrera.isc,
      semestre: 3,
    ),
    Usuario(
      id: 'A2',
      nombre: 'Luis Pérez',
      apodo: 'Lucho',
      boleta: '2023000002',
      rol: Rol.alumno,
      turno: Turno.vespertino,
      trabaja: true,
      horarioLaboral: 'L-S 18:00-22:00',
      correo: 'luis@krono.mx',
      genero: Genero.masculino,
      carrera: Carrera.isc,
      semestre: 4,
    ),
    Usuario(
      id: 'A3',
      nombre: 'Sofía Ruiz',
      boleta: '2023000003',
      rol: Rol.alumno,
      turno: Turno.mixto,
      trabaja: false,
      correo: 'sofia@krono.mx',
      genero: Genero.femenino,
      carrera: Carrera.isc,
      semestre: 2,
    ),
    Usuario(
      id: 'A4',
      nombre: 'Valeria Mendoza',
      apodo: 'Vale',
      boleta: '2023000004',
      rol: Rol.alumno,
      turno: Turno.matutino,
      correo: 'valeria@krono.mx',
      genero: Genero.femenino,
      carrera: Carrera.lcd,
      semestre: 3,
    ),
    Usuario(
      id: 'A5',
      nombre: 'Diego Hernández',
      apodo: 'Diego',
      boleta: '2023000005',
      rol: Rol.alumno,
      turno: Turno.vespertino,
      trabaja: true,
      horarioLaboral: 'L-V 18:30-22:00',
      correo: 'diego@krono.mx',
      genero: Genero.masculino,
      carrera: Carrera.iia,
      semestre: 5,
    ),
    Usuario(
      id: 'A6',
      nombre: 'Camila Flores',
      boleta: '2023000006',
      rol: Rol.alumno,
      turno: Turno.mixto,
      correo: 'camila@krono.mx',
      genero: Genero.femenino,
      carrera: Carrera.lcd,
      semestre: 8,
    ),
    // Profesores (nº de empleado de 10 dígitos numéricos; nombre SIN título)
    Usuario(
      id: 'P1',
      nombre: 'Ramírez',
      boleta: '1000000001',
      rol: Rol.profesor,
      turno: Turno.matutino,
      correo: 'ramirez@krono.mx',
      genero: Genero.masculino,
    ),
    Usuario(
      id: 'P2',
      nombre: 'Torres',
      boleta: '1000000002',
      rol: Rol.profesor,
      turno: Turno.vespertino,
      correo: 'torres@krono.mx',
      genero: Genero.femenino,
    ),
    Usuario(
      id: 'P3',
      nombre: 'Sánchez',
      boleta: '1000000003',
      rol: Rol.profesor,
      turno: Turno.mixto,
      correo: 'sanchez@krono.mx',
      genero: Genero.noEspecificado,
    ),
  ];

  // ---------- MATERIAS ----------
  static final materias = <Materia>[
    Materia(id: 'M1', nombre: 'Cálculo Diferencial', clave: 'MAT-101'),
    Materia(id: 'M2', nombre: 'Física I', clave: 'FIS-101'),
    Materia(id: 'M3', nombre: 'Programación', clave: 'PRO-201'),
    Materia(id: 'M4', nombre: 'Química', clave: 'QUI-101'),
    Materia(id: 'M5', nombre: 'Historia de la Ciencia', clave: 'HIS-101'),
    Materia(id: 'M6', nombre: 'Estadística Descriptiva', clave: 'LCD-101'),
    Materia(id: 'M7', nombre: 'Programación para Datos', clave: 'LCD-201'),
    Materia(
      id: 'M8',
      nombre: 'Fundamentos de Ciencia de Datos',
      clave: 'LCD-102',
    ),
    Materia(
      id: 'M9',
      nombre: 'Fundamentos de Inteligencia Artificial',
      clave: 'IIA-301',
    ),
    Materia(id: 'M10', nombre: 'Algoritmos Inteligentes', clave: 'IIA-302'),
    Materia(id: 'M11', nombre: 'Aprendizaje Automático', clave: 'IIA-401'),
    Materia(id: 'M12', nombre: 'Bases de Datos', clave: 'LCD-301'),
  ];

  // ---------- GRUPOS ----------
  static final grupos = <Grupo>[
    Grupo(
      id: 'G1',
      materiaId: 'M1',
      profesorId: 'P1',
      salon: '1001',
      periodo: '2026-1',
      carrera: Carrera.isc,
      semestre: 1,
    ),
    Grupo(
      id: 'G2',
      materiaId: 'M1',
      profesorId: 'P2',
      salon: '2001',
      periodo: '2026-1',
      carrera: Carrera.isc,
      semestre: 1,
    ),
    Grupo(
      id: 'G3',
      materiaId: 'M3',
      profesorId: 'P1',
      salon: '1102',
      periodo: '2026-1',
      carrera: Carrera.isc,
      semestre: 2,
    ),
    Grupo(
      id: 'G4',
      materiaId: 'M2',
      profesorId: 'P2',
      salon: '3101',
      periodo: '2026-1',
      carrera: Carrera.isc,
      semestre: 2,
    ),
    Grupo(
      id: 'G5',
      materiaId: 'M4',
      profesorId: 'P3',
      salon: '4201',
      periodo: '2026-1',
      carrera: Carrera.isc,
      semestre: 2,
    ),
    Grupo(
      id: 'G6',
      materiaId: 'M5',
      profesorId: 'P3',
      salon: '1203',
      periodo: '2026-1',
      carrera: Carrera.isc,
      semestre: 1,
    ),
    Grupo(
      id: 'G7',
      materiaId: 'M6',
      profesorId: 'P1',
      salon: '2102',
      periodo: '2026-1',
      carrera: Carrera.lcd,
      semestre: 1,
    ),
    Grupo(
      id: 'G8',
      materiaId: 'M7',
      profesorId: 'P2',
      salon: '3201',
      periodo: '2026-1',
      carrera: Carrera.lcd,
      semestre: 2,
    ),
    Grupo(
      id: 'G9',
      materiaId: 'M8',
      profesorId: 'P3',
      salon: '4101',
      periodo: '2026-1',
      carrera: Carrera.lcd,
      semestre: 1,
    ),
    Grupo(
      id: 'G10',
      materiaId: 'M9',
      profesorId: 'P1',
      salon: '1202',
      periodo: '2026-1',
      carrera: Carrera.iia,
      semestre: 3,
    ),
    Grupo(
      id: 'G11',
      materiaId: 'M10',
      profesorId: 'P2',
      salon: '3202',
      periodo: '2026-1',
      carrera: Carrera.iia,
      semestre: 3,
    ),
    Grupo(
      id: 'G12',
      materiaId: 'M11',
      profesorId: 'P3',
      salon: '4202',
      periodo: '2026-1',
      carrera: Carrera.iia,
      semestre: 4,
    ),
    Grupo(
      id: 'G13',
      materiaId: 'M12',
      profesorId: 'P1',
      salon: '2210',
      periodo: '2026-1',
      carrera: Carrera.lcd,
      semestre: 3,
    ),
  ];

  // ---------- INSCRIPCIÓN alumno → grupo ----------
  static final inscripciones = <String, List<String>>{
    'A1': ['G1', 'G3', 'G4', 'G6'],
    'A2': ['G2', 'G3', 'G5', 'G6'],
    'A3': ['G1', 'G4', 'G5', 'G6'],
    'A4': ['G7', 'G8', 'G9', 'G13'],
    'A5': ['G10', 'G11', 'G12'],
    'A6': ['G7', 'G8', 'G9'],
  };

  // Se conserva una sola fuente para que horarios de alumnos y profesores
  // siempre muestren el mismo grupo, salón y bloque.
  static const _bloquesPorGrupo = <String, (int, String)>{
    'G1': (1, '07:00'),
    'G2': (2, '07:00'),
    'G3': (1, '08:30'),
    'G4': (3, '07:00'),
    'G5': (4, '07:00'),
    'G6': (1, '10:30'),
    'G7': (2, '08:30'),
    'G8': (3, '08:30'),
    'G9': (4, '08:30'),
    'G10': (2, '10:30'),
    'G11': (3, '10:30'),
    'G12': (5, '07:00'),
    'G13': (4, '10:30'),
  };

  static final horariosPorGrupo = <String, ClaseHorario>{
    for (final grupo in grupos)
      grupo.id: ClaseHorario(
        id: 'H${grupo.id.substring(1)}',
        grupoId: grupo.id,
        diaSemana: _bloquesPorGrupo[grupo.id]!.$1,
        horaInicio: _bloquesPorGrupo[grupo.id]!.$2,
        horaFin: _finDeBloque(_bloquesPorGrupo[grupo.id]!.$2),
        salon: grupo.salon,
        esLaboratorio:
            grupo.materiaId == 'M3' ||
            grupo.materiaId == 'M4' ||
            grupo.materiaId == 'M7' ||
            grupo.materiaId == 'M11',
      ),
  };

  static String _finDeBloque(String inicio) =>
      HorarioAcademico.bloques.firstWhere((bloque) => bloque.$1 == inicio).$2;

  static final horariosAlumnos = <String, List<ClaseHorario>>{
    for (final entrada in inscripciones.entries)
      entrada.key: entrada.value.map((id) => horariosPorGrupo[id]!).toList(),
  };

  static final horariosProfesores = <String, List<ClaseHorario>>{
    for (final profesor in usuarios.where((u) => u.rol == Rol.profesor))
      profesor.id: grupos
          .where((grupo) => grupo.profesorId == profesor.id)
          .map((grupo) => horariosPorGrupo[grupo.id]!)
          .toList(),
  };

  // ---------- CITAS DE EJEMPLO ----------
  static List<Cita> citasIniciales() => [
    Cita(
      id: 'C1',
      alumnoId: 'A1',
      profesorId: 'P1',
      grupoId: 'G1',
      fechaHora: DateTime.now().add(const Duration(days: 2, hours: 2)),
      motivo: 'Dudas de la unidad 3',
    ),
    Cita(
      id: 'C2',
      alumnoId: 'A2',
      profesorId: 'P1',
      grupoId: 'G3',
      fechaHora: DateTime.now().add(const Duration(days: 1, hours: 4)),
      motivo: 'Revisión de proyecto',
      estado: EstadoCita.aceptada,
      respuestaProfesor: 'Nos vemos en el salón 1102',
    ),
    Cita(
      id: 'C3',
      alumnoId: 'A4',
      profesorId: 'P1',
      grupoId: 'G7',
      fechaHora: DateTime.now().add(const Duration(days: 3, hours: 3)),
      motivo: 'Revisión del análisis estadístico',
      estado: EstadoCita.aceptada,
      respuestaProfesor: 'Trae los resultados de la práctica.',
    ),
    Cita(
      id: 'C4',
      alumnoId: 'A5',
      profesorId: 'P2',
      grupoId: 'G11',
      fechaHora: DateTime.now().add(const Duration(days: 4, hours: 2)),
      motivo: 'Dudas de algoritmos inteligentes',
    ),
    Cita(
      id: 'C5',
      alumnoId: 'A6',
      profesorId: 'P3',
      grupoId: 'G9',
      fechaHora: DateTime.now().add(const Duration(days: 5, hours: 1)),
      motivo: 'Asesoría de fundamentos de datos',
      estado: EstadoCita.aceptada,
    ),
  ];

  // ---------- AMISTADES DE EJEMPLO ----------
  static List<Amistad> amistadesIniciales() => [
    Amistad(
      id: 'AM1',
      deAlumnoId: 'A1',
      paraAlumnoId: 'A2',
      estado: EstadoAmistad.aceptada,
    ),
    Amistad(
      id: 'AM2',
      deAlumnoId: 'A1',
      paraAlumnoId: 'A3',
      estado: EstadoAmistad.aceptada,
    ),
    Amistad(
      id: 'AM3',
      deAlumnoId: 'A4',
      paraAlumnoId: 'A6',
      estado: EstadoAmistad.aceptada,
    ),
  ];

  // ---------- HELPERS ----------
  static Usuario usuarioPorId(String id) =>
      usuarios.firstWhere((u) => u.id == id);

  static Grupo grupoPorId(String id) => grupos.firstWhere((g) => g.id == id);

  static Materia materiaPorId(String id) =>
      materias.firstWhere((m) => m.id == id);

  /// Ejecuta validaciones una vez al iniciar la app.
  static void validarTodo() {
    _validarUnicidad(usuarios);
    for (final g in grupos) {
      assert(
        usuarios.any((u) => u.id == g.profesorId && u.rol == Rol.profesor),
        'Grupo ${g.id} tiene profesorId inexistente o no-profesor: ${g.profesorId}',
      );
      assert(
        materias.any((m) => m.id == g.materiaId),
        'Grupo ${g.id} tiene materiaId inexistente: ${g.materiaId}',
      );
    }
    inscripciones.forEach((alumnoId, gIds) {
      assert(
        usuarios.any((u) => u.id == alumnoId && u.rol == Rol.alumno),
        'Inscripción con alumnoId inválido: $alumnoId',
      );
      for (final gid in gIds) {
        final grupoExiste = grupos.any((g) => g.id == gid);
        assert(
          grupoExiste,
          'Inscripción de $alumnoId referencia grupo inexistente: $gid',
        );
        if (grupoExiste) {
          final alumno = usuarioPorId(alumnoId);
          final grupo = grupoPorId(gid);
          assert(
            alumno.carrera == grupo.carrera,
            'El grupo $gid no corresponde a la carrera de $alumnoId',
          );
        }
      }
    });
    _validarHorarios();
  }
}
