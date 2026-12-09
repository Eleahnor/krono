/// Roles de la arquitectura multi-rol (RF-06).
enum Rol { alumno, profesor, directorExterno, catt, moderador }

extension RolX on Rol {
  String get etiqueta => switch (this) {
        Rol.alumno => 'Alumno',
        Rol.profesor => 'Profesor',
        Rol.directorExterno => 'Director externo',
        Rol.catt => 'CATT',
        Rol.moderador => 'Moderador de espacios',
      };

  /// Puede recibir solicitudes de cita y registrar disponibilidad.
  bool get atiendeCitas => this == Rol.profesor || this == Rol.directorExterno;
}

enum Turno { matutino, vespertino, mixto }

extension TurnoX on Turno {
  String get etiqueta => switch (this) {
        Turno.matutino => 'Matutino',
        Turno.vespertino => 'Vespertino',
        Turno.mixto => 'Mixto',
      };
}

enum Genero { masculino, femenino, noEspecificado }

enum Carrera { isc, lcd, iia }

extension CarreraX on Carrera {
  String get codigo => name.toUpperCase();

  String get nombre => switch (this) {
        Carrera.isc => 'Ingeniería en Sistemas Computacionales',
        Carrera.lcd => 'Licenciatura en Ciencia de Datos',
        Carrera.iia => 'Ingeniería en Inteligencia Artificial',
      };

  /// Letra que identifica la carrera en la clave de grupo (RN-05).
  String get letraGrupo => switch (this) {
        Carrera.lcd => 'A',
        Carrera.iia => 'B',
        Carrera.isc => 'C',
      };

  static Carrera? desdeLetra(String letra) => switch (letra.toUpperCase()) {
        'A' => Carrera.lcd,
        'B' => Carrera.iia,
        'C' => Carrera.isc,
        _ => null,
      };
}

/// Estado visible del profesor para los alumnos (RF-04).
enum EstadoProfesor { disponible, ocupado, enClase, fuera }

extension EstadoProfesorX on EstadoProfesor {
  String get etiqueta => switch (this) {
        EstadoProfesor.disponible => 'Disponible',
        EstadoProfesor.ocupado => 'Ocupado',
        EstadoProfesor.enClase => 'En clase',
        EstadoProfesor.fuera => 'Fuera',
      };
}

T _enumPorNombre<T extends Enum>(List<T> valores, Object? nombre, T defecto) {
  for (final v in valores) {
    if (v.name == nombre) return v;
  }
  return defecto;
}

class Usuario {
  final String id;
  final String nombre;
  final String? apodo;

  /// Boleta (alumno) o número de empleado (profesor). Vacío para roles que
  /// solo inician con correo (director externo).
  final String identificador;
  final Rol rol;
  final Turno turno;
  final Genero genero;

  /// Correo personal (RN-04) y correo institucional vinculado después.
  final String? correo;
  final String? correoInstitucional;
  final String? fotoPath;

  // Situación laboral (RF-04): ocultable para los demás.
  final bool trabaja;
  final String? horarioLaboral;
  final bool mostrarSituacionLaboral;

  // Datos de alumno.
  final Carrera? carrera;
  final int? semestre;
  final String? tutorId;

  // Datos de profesor.
  final String? cubiculo;
  final EstadoProfesor estadoProfesor;
  final int anticipacionHoras;
  final bool esTutor;

  const Usuario({
    required this.id,
    required this.nombre,
    required this.identificador,
    required this.rol,
    this.apodo,
    this.turno = Turno.matutino,
    this.genero = Genero.noEspecificado,
    this.correo,
    this.correoInstitucional,
    this.fotoPath,
    this.trabaja = false,
    this.horarioLaboral,
    this.mostrarSituacionLaboral = false,
    this.carrera,
    this.semestre,
    this.tutorId,
    this.cubiculo,
    this.estadoProfesor = EstadoProfesor.disponible,
    this.anticipacionHoras = 24,
    this.esTutor = false,
  });

  bool get esAlumno => rol == Rol.alumno;
  bool get atiendeCitas => rol.atiendeCitas;

  /// Alumnos: apodo o nombre. Profesores: "Prof./Profa. Nombre".
  /// Directores externos: solo su nombre.
  String get nombreMostrar {
    if (rol == Rol.directorExterno) return nombre;
    if (atiendeCitas) {
      final titulo = genero == Genero.femenino ? 'Profa.' : 'Prof.';
      return '$titulo $nombre';
    }
    return (apodo?.trim().isNotEmpty ?? false) ? apodo! : nombre;
  }

  String get iniciales {
    final partes = nombre.trim().split(RegExp(r'\s+'));
    final letras = partes.take(2).map((p) => p.isEmpty ? '' : p[0]).join();
    return letras.toUpperCase();
  }

  static const Object _sin = Object();

  Usuario copyWith({
    String? nombre,
    Object? apodo = _sin,
    Turno? turno,
    Genero? genero,
    Object? correo = _sin,
    Object? correoInstitucional = _sin,
    Object? fotoPath = _sin,
    bool? trabaja,
    Object? horarioLaboral = _sin,
    bool? mostrarSituacionLaboral,
    Object? carrera = _sin,
    Object? semestre = _sin,
    Object? tutorId = _sin,
    Object? cubiculo = _sin,
    EstadoProfesor? estadoProfesor,
    int? anticipacionHoras,
    bool? esTutor,
  }) {
    return Usuario(
      id: id,
      nombre: nombre ?? this.nombre,
      identificador: identificador,
      rol: rol,
      apodo: identical(apodo, _sin) ? this.apodo : apodo as String?,
      turno: turno ?? this.turno,
      genero: genero ?? this.genero,
      correo: identical(correo, _sin) ? this.correo : correo as String?,
      correoInstitucional: identical(correoInstitucional, _sin)
          ? this.correoInstitucional
          : correoInstitucional as String?,
      fotoPath: identical(fotoPath, _sin) ? this.fotoPath : fotoPath as String?,
      trabaja: trabaja ?? this.trabaja,
      horarioLaboral: identical(horarioLaboral, _sin)
          ? this.horarioLaboral
          : horarioLaboral as String?,
      mostrarSituacionLaboral:
          mostrarSituacionLaboral ?? this.mostrarSituacionLaboral,
      carrera: identical(carrera, _sin) ? this.carrera : carrera as Carrera?,
      semestre: identical(semestre, _sin) ? this.semestre : semestre as int?,
      tutorId: identical(tutorId, _sin) ? this.tutorId : tutorId as String?,
      cubiculo: identical(cubiculo, _sin) ? this.cubiculo : cubiculo as String?,
      estadoProfesor: estadoProfesor ?? this.estadoProfesor,
      anticipacionHoras: anticipacionHoras ?? this.anticipacionHoras,
      esTutor: esTutor ?? this.esTutor,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'nombre': nombre,
        'apodo': apodo,
        'identificador': identificador,
        'rol': rol.name,
        'turno': turno.name,
        'genero': genero.name,
        'correo': correo,
        'correo_institucional': correoInstitucional,
        'foto_path': fotoPath,
        'trabaja': trabaja,
        'horario_laboral': horarioLaboral,
        'mostrar_situacion_laboral': mostrarSituacionLaboral,
        'carrera': carrera?.name,
        'semestre': semestre,
        'tutor_id': tutorId,
        'cubiculo': cubiculo,
        'estado_profesor': estadoProfesor.name,
        'anticipacion_horas': anticipacionHoras,
        'es_tutor': esTutor,
      };

  factory Usuario.fromJson(Map<String, dynamic> j) => Usuario(
        id: j['id'] as String,
        nombre: j['nombre'] as String,
        apodo: j['apodo'] as String?,
        identificador: (j['identificador'] as String?) ?? '',
        rol: _enumPorNombre(Rol.values, j['rol'], Rol.alumno),
        turno: _enumPorNombre(Turno.values, j['turno'], Turno.matutino),
        genero: _enumPorNombre(Genero.values, j['genero'], Genero.noEspecificado),
        correo: j['correo'] as String?,
        correoInstitucional: j['correo_institucional'] as String?,
        fotoPath: j['foto_path'] as String?,
        trabaja: (j['trabaja'] as bool?) ?? false,
        horarioLaboral: j['horario_laboral'] as String?,
        mostrarSituacionLaboral:
            (j['mostrar_situacion_laboral'] as bool?) ?? false,
        carrera: j['carrera'] == null
            ? null
            : _enumPorNombre(Carrera.values, j['carrera'], Carrera.isc),
        semestre: (j['semestre'] as num?)?.toInt(),
        tutorId: j['tutor_id'] as String?,
        cubiculo: j['cubiculo'] as String?,
        estadoProfesor: _enumPorNombre(
          EstadoProfesor.values,
          j['estado_profesor'],
          EstadoProfesor.disponible,
        ),
        anticipacionHoras: (j['anticipacion_horas'] as num?)?.toInt() ?? 24,
        esTutor: (j['es_tutor'] as bool?) ?? false,
      );
}
