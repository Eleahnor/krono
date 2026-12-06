// lib/models/cita.dart

/// Estado del ciclo de vida de una cita.
/// Definido aquí para que cualquier archivo que importe 'cita.dart'
/// tenga acceso a EstadoCita sin necesidad de otro import.
enum EstadoCita {
  pendiente,
  aceptada,
  rechazada,
  cancelada,
  reagendacionPendienteProfesor,
  reagendacionPendienteAlumno,
}

extension EstadoCitaLabel on EstadoCita {
  String get etiqueta {
    switch (this) {
      case EstadoCita.pendiente:
        return 'Pendiente';
      case EstadoCita.aceptada:
        return 'Aceptada';
      case EstadoCita.rechazada:
        return 'Rechazada';
      case EstadoCita.cancelada:
        return 'Cancelada';
      case EstadoCita.reagendacionPendienteProfesor:
        return 'Reagendación del profesor';
      case EstadoCita.reagendacionPendienteAlumno:
        return 'Reagendación del alumno';
    }
  }
}

class Cita {
  final String id;
  final String alumnoId;
  final String profesorId; // redundante pero útil para filtrar rápido
  final String grupoId;
  final DateTime fechaHora;
  final String motivo;
  final EstadoCita estado;
  final String? respuestaProfesor;
  final DateTime? fechaHoraPropuesta;
  final String? mensajeReagendacion;
  final EstadoCita? estadoBaseReagendacion;
  final String? equipoId;
  final List<String> alumnoIds;

  const Cita({
    required this.id,
    required this.alumnoId,
    required this.profesorId,
    required this.grupoId,
    required this.fechaHora,
    required this.motivo,
    this.estado = EstadoCita.pendiente,
    this.respuestaProfesor,
    this.fechaHoraPropuesta,
    this.mensajeReagendacion,
    this.estadoBaseReagendacion,
    this.equipoId,
    this.alumnoIds = const [],
  });

  List<String> get participantes =>
      alumnoIds.isEmpty ? [alumnoId] : List.unmodifiable(alumnoIds);

  /// Sentinels permiten limpiar valores nullable explícitamente.
  static const Object _unset = Object();

  Cita copyWith({
    String? id,
    String? alumnoId,
    String? profesorId,
    String? grupoId,
    DateTime? fechaHora,
    String? motivo,
    EstadoCita? estado,
    Object? respuestaProfesor = _unset,
    Object? fechaHoraPropuesta = _unset,
    Object? mensajeReagendacion = _unset,
    Object? estadoBaseReagendacion = _unset,
    Object? equipoId = _unset,
    List<String>? alumnoIds,
  }) {
    return Cita(
      id: id ?? this.id,
      alumnoId: alumnoId ?? this.alumnoId,
      profesorId: profesorId ?? this.profesorId,
      grupoId: grupoId ?? this.grupoId,
      fechaHora: fechaHora ?? this.fechaHora,
      motivo: motivo ?? this.motivo,
      estado: estado ?? this.estado,
      respuestaProfesor: identical(respuestaProfesor, _unset)
          ? this.respuestaProfesor
          : respuestaProfesor as String?,
      fechaHoraPropuesta: identical(fechaHoraPropuesta, _unset)
          ? this.fechaHoraPropuesta
          : fechaHoraPropuesta as DateTime?,
      mensajeReagendacion: identical(mensajeReagendacion, _unset)
          ? this.mensajeReagendacion
          : mensajeReagendacion as String?,
      estadoBaseReagendacion: identical(estadoBaseReagendacion, _unset)
          ? this.estadoBaseReagendacion
          : estadoBaseReagendacion as EstadoCita?,
      equipoId: identical(equipoId, _unset)
          ? this.equipoId
          : equipoId as String?,
      alumnoIds: alumnoIds ?? this.alumnoIds,
    );
  }

  Map<String, dynamic> toMap() => {
    'id': id,
    'alumnoId': alumnoId,
    'profesorId': profesorId,
    'grupoId': grupoId,
    'fechaHora': fechaHora.toIso8601String(),
    'motivo': motivo,
    'estado': estado.name,
    'respuestaProfesor': respuestaProfesor,
    'fechaHoraPropuesta': fechaHoraPropuesta?.toIso8601String(),
    'mensajeReagendacion': mensajeReagendacion,
    'estadoBaseReagendacion': estadoBaseReagendacion?.name,
    'equipoId': equipoId,
    'alumnoIds': alumnoIds,
  };

  factory Cita.fromMap(Map<String, dynamic> map) => Cita(
    id: map['id'] as String,
    alumnoId: map['alumnoId'] as String,
    profesorId: map['profesorId'] as String,
    grupoId: map['grupoId'] as String,
    fechaHora: DateTime.parse(map['fechaHora'] as String),
    motivo: map['motivo'] as String,
    estado: EstadoCita.values.byName(map['estado'] as String),
    respuestaProfesor: map['respuestaProfesor'] as String?,
    fechaHoraPropuesta: map['fechaHoraPropuesta'] == null
        ? null
        : DateTime.parse(map['fechaHoraPropuesta'] as String),
    mensajeReagendacion: map['mensajeReagendacion'] as String?,
    estadoBaseReagendacion: map['estadoBaseReagendacion'] == null
        ? null
        : EstadoCita.values.byName(map['estadoBaseReagendacion'] as String),
    equipoId: map['equipoId'] as String?,
    alumnoIds: (map['alumnoIds'] as List?)?.cast<String>() ?? const [],
  );

  @override
  String toString() =>
      'Cita(id: $id, alumno: $alumnoId, profesor: $profesorId, '
      'grupo: $grupoId, estado: ${estado.name})';
}
