import 'usuario.dart';

/// Unidad de aprendizaje.
class Materia {
  final String id;
  final String nombre;
  final String clave;

  const Materia({required this.id, required this.nombre, required this.clave});

  Map<String, dynamic> toJson() => {'id': id, 'nombre': nombre, 'clave': clave};

  factory Materia.fromJson(Map<String, dynamic> j) => Materia(
        id: j['id'] as String,
        nombre: j['nombre'] as String,
        clave: (j['clave'] as String?) ?? '',
      );
}

/// Grupo + materia en un periodo (registro "Grupo + Materia" de RF-07).
class Grupo {
  final String id;

  /// Clave del grupo según RN-05, p. ej. "3CM1".
  final String clave;
  final String materiaId;
  final String? profesorId;
  final String periodo;
  final Carrera? carrera;
  final int? semestre;
  final String? creadoPor;

  const Grupo({
    required this.id,
    required this.clave,
    required this.materiaId,
    required this.periodo,
    this.profesorId,
    this.carrera,
    this.semestre,
    this.creadoPor,
  });

  Grupo copyWith({String? profesorId}) => Grupo(
        id: id,
        clave: clave,
        materiaId: materiaId,
        periodo: periodo,
        profesorId: profesorId ?? this.profesorId,
        carrera: carrera,
        semestre: semestre,
        creadoPor: creadoPor,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'clave': clave,
        'materia_id': materiaId,
        'profesor_id': profesorId,
        'periodo': periodo,
        'carrera': carrera?.name,
        'semestre': semestre,
        'creado_por': creadoPor,
      };

  factory Grupo.fromJson(Map<String, dynamic> j) => Grupo(
        id: j['id'] as String,
        clave: j['clave'] as String,
        materiaId: j['materia_id'] as String,
        profesorId: j['profesor_id'] as String?,
        periodo: (j['periodo'] as String?) ?? '',
        carrera: Carrera.values
            .where((c) => c.name == j['carrera'])
            .firstOrNull,
        semestre: (j['semestre'] as num?)?.toInt(),
        creadoPor: j['creado_por'] as String?,
      );
}

/// Sesión semanal de un grupo (día, rango y salón o laboratorio).
class ClaseHorario {
  final String id;
  final String grupoId;

  /// 1 = lunes … 7 = domingo.
  final int diaSemana;
  final String horaInicio;
  final String horaFin;
  final String salon;
  final bool esLaboratorio;

  const ClaseHorario({
    required this.id,
    required this.grupoId,
    required this.diaSemana,
    required this.horaInicio,
    required this.horaFin,
    required this.salon,
    this.esLaboratorio = false,
  });

  ClaseHorario copyWith({
    int? diaSemana,
    String? horaInicio,
    String? horaFin,
    String? salon,
    bool? esLaboratorio,
  }) =>
      ClaseHorario(
        id: id,
        grupoId: grupoId,
        diaSemana: diaSemana ?? this.diaSemana,
        horaInicio: horaInicio ?? this.horaInicio,
        horaFin: horaFin ?? this.horaFin,
        salon: salon ?? this.salon,
        esLaboratorio: esLaboratorio ?? this.esLaboratorio,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'grupo_id': grupoId,
        'dia_semana': diaSemana,
        'hora_inicio': horaInicio,
        'hora_fin': horaFin,
        'salon': salon,
        'es_laboratorio': esLaboratorio,
      };

  factory ClaseHorario.fromJson(Map<String, dynamic> j) => ClaseHorario(
        id: j['id'] as String,
        grupoId: j['grupo_id'] as String,
        diaSemana: (j['dia_semana'] as num).toInt(),
        horaInicio: _hhmm(j['hora_inicio'] as String),
        horaFin: _hhmm(j['hora_fin'] as String),
        salon: (j['salon'] as String?) ?? '',
        esLaboratorio: (j['es_laboratorio'] as bool?) ?? false,
      );
}

/// PostgreSQL devuelve `time` como "HH:mm:ss"; la app usa "HH:mm".
String _hhmm(String valor) => valor.length > 5 ? valor.substring(0, 5) : valor;

/// Relación alumno ↔ grupo.
class Inscripcion {
  final String id;
  final String alumnoId;
  final String grupoId;

  const Inscripcion({
    required this.id,
    required this.alumnoId,
    required this.grupoId,
  });

  factory Inscripcion.de(String alumnoId, String grupoId) => Inscripcion(
        id: '${alumnoId}_$grupoId',
        alumnoId: alumnoId,
        grupoId: grupoId,
      );

  Map<String, dynamic> toJson() =>
      {'id': id, 'alumno_id': alumnoId, 'grupo_id': grupoId};

  factory Inscripcion.fromJson(Map<String, dynamic> j) => Inscripcion(
        id: j['id'] as String,
        alumnoId: j['alumno_id'] as String,
        grupoId: j['grupo_id'] as String,
      );
}

/// Alumno en la lista de un grupo que sube o captura el profesor (RF-09).
///
/// Es independiente de [Inscripcion]: el alumno puede no tener cuenta aún.
/// Cuando se registra con esa boleta, la app lo reconoce como alumno de clase
/// del profesor (RF-18) y le sugiere agregar el grupo a su horario.
class AlumnoLista {
  final String id;
  final String grupoId;
  final String boleta;
  final String nombre;
  final String? creadoPor;

  const AlumnoLista({
    required this.id,
    required this.grupoId,
    required this.boleta,
    required this.nombre,
    this.creadoPor,
  });

  factory AlumnoLista.de({
    required String grupoId,
    required String boleta,
    required String nombre,
    String? creadoPor,
  }) {
    final b = boleta.trim().toUpperCase();
    return AlumnoLista(
      id: '${grupoId}_$b',
      grupoId: grupoId,
      boleta: b,
      nombre: nombre.trim(),
      creadoPor: creadoPor,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'grupo_id': grupoId,
        'boleta': boleta,
        'nombre': nombre,
        'creado_por': creadoPor,
      };

  factory AlumnoLista.fromJson(Map<String, dynamic> j) => AlumnoLista(
        id: j['id'] as String,
        grupoId: j['grupo_id'] as String,
        boleta: j['boleta'] as String,
        nombre: j['nombre'] as String,
        creadoPor: j['creado_por'] as String?,
      );
}

/// Franja de disponibilidad del profesor (RF-16).
class Franja {
  final String id;
  final String profesorId;
  final int diaSemana;
  final String horaInicio;
  final String horaFin;
  final String? lugar;

  const Franja({
    required this.id,
    required this.profesorId,
    required this.diaSemana,
    required this.horaInicio,
    required this.horaFin,
    this.lugar,
  });

  Franja copyWith({
    int? diaSemana,
    String? horaInicio,
    String? horaFin,
    String? lugar,
  }) =>
      Franja(
        id: id,
        profesorId: profesorId,
        diaSemana: diaSemana ?? this.diaSemana,
        horaInicio: horaInicio ?? this.horaInicio,
        horaFin: horaFin ?? this.horaFin,
        lugar: lugar ?? this.lugar,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'profesor_id': profesorId,
        'dia_semana': diaSemana,
        'hora_inicio': horaInicio,
        'hora_fin': horaFin,
        'lugar': lugar,
      };

  factory Franja.fromJson(Map<String, dynamic> j) => Franja(
        id: j['id'] as String,
        profesorId: j['profesor_id'] as String,
        diaSemana: (j['dia_semana'] as num).toInt(),
        horaInicio: _hhmm(j['hora_inicio'] as String),
        horaFin: _hhmm(j['hora_fin'] as String),
        lugar: j['lugar'] as String?,
      );
}

/// Punto del croquis de ESCOM (RF-11). Coordenadas relativas 0..1.
class Edificio {
  final String id;
  final String nombre;
  final double x;
  final double y;
  final int pisos;

  const Edificio({
    required this.id,
    required this.nombre,
    required this.x,
    required this.y,
    this.pisos = 3,
  });

  Edificio copyWith({double? x, double? y}) =>
      Edificio(id: id, nombre: nombre, x: x ?? this.x, y: y ?? this.y, pisos: pisos);

  Map<String, dynamic> toJson() =>
      {'id': id, 'nombre': nombre, 'x': x, 'y': y, 'pisos': pisos};

  factory Edificio.fromJson(Map<String, dynamic> j) => Edificio(
        id: j['id'] as String,
        nombre: j['nombre'] as String,
        x: (j['x'] as num).toDouble(),
        y: (j['y'] as num).toDouble(),
        pisos: (j['pisos'] as num?)?.toInt() ?? 3,
      );
}
