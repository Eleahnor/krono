/// Ciclo de vida de una cita (RF-20).
enum EstadoCita { pendiente, aceptada, rechazada, reagendada, cancelada, finalizada }

extension EstadoCitaX on EstadoCita {
  String get etiqueta => switch (this) {
        EstadoCita.pendiente => 'Pendiente',
        EstadoCita.aceptada => 'Aceptada',
        EstadoCita.rechazada => 'Rechazada',
        EstadoCita.reagendada => 'Reagendada',
        EstadoCita.cancelada => 'Cancelada',
        EstadoCita.finalizada => 'Finalizada',
      };

  /// Estados que ocupan la franja del profesor.
  bool get ocupaHorario =>
      this == EstadoCita.pendiente ||
      this == EstadoCita.aceptada ||
      this == EstadoCita.reagendada;

  bool get esTerminal =>
      this == EstadoCita.cancelada || this == EstadoCita.finalizada;
}

/// Propósito de la solicitud (RF-17).
enum PropositoCita {
  revisionTT,
  asesoriaPersonal,
  asesoriaGrupal,
  solicitudDireccion,
  tutoria,
  otro,
}

extension PropositoCitaX on PropositoCita {
  String get etiqueta => switch (this) {
        PropositoCita.revisionTT => 'Revisión de TT',
        PropositoCita.asesoriaPersonal => 'Asesoría personal',
        PropositoCita.asesoriaGrupal => 'Asesoría grupal',
        PropositoCita.solicitudDireccion => 'Solicitud de dirección',
        PropositoCita.tutoria => 'Tutoría',
        PropositoCita.otro => 'Otro',
      };
}

/// Contexto con el que llega etiquetada la solicitud (RF-18).
enum ContextoCita { equipoTT, clase, tutorado, otro }

extension ContextoCitaX on ContextoCita {
  String get etiqueta => switch (this) {
        ContextoCita.equipoTT => 'Equipo TT',
        ContextoCita.clase => 'Alumno de clase',
        ContextoCita.tutorado => 'Tutorado',
        ContextoCita.otro => 'Otro',
      };

  /// Prioridad al ordenar solicitudes del profesor (menor = más prioritaria).
  int get prioridad => index;
}

/// Encuesta y confirmación de cierre de una de las partes (RF-25).
class CierreCita {
  final String usuarioId;
  final bool realizada;
  final bool lugarRespetado;
  final bool duracionAdecuada;
  final String? observaciones;
  final DateTime fecha;

  const CierreCita({
    required this.usuarioId,
    required this.realizada,
    required this.lugarRespetado,
    required this.duracionAdecuada,
    required this.fecha,
    this.observaciones,
  });

  Map<String, dynamic> toJson() => {
        'usuario_id': usuarioId,
        'realizada': realizada,
        'lugar_respetado': lugarRespetado,
        'duracion_adecuada': duracionAdecuada,
        'observaciones': observaciones,
        'fecha': fecha.toUtc().toIso8601String(),
      };

  factory CierreCita.fromJson(Map<String, dynamic> j) => CierreCita(
        usuarioId: j['usuario_id'] as String,
        realizada: (j['realizada'] as bool?) ?? true,
        lugarRespetado: (j['lugar_respetado'] as bool?) ?? true,
        duracionAdecuada: (j['duracion_adecuada'] as bool?) ?? true,
        observaciones: j['observaciones'] as String?,
        fecha: DateTime.parse(j['fecha'] as String).toLocal(),
      );
}

class Cita {
  final String id;

  /// Alumno que solicitó (o responsable del equipo/TT).
  final String solicitanteId;

  /// Todos los alumnos asistentes (RF-19). Incluye al solicitante.
  final List<String> alumnoIds;
  final String profesorId;
  final DateTime fechaHora;
  final int duracionMin;
  final PropositoCita proposito;
  final String? propositoOtro;
  final ContextoCita contexto;
  final String? grupoId;
  final String? ttId;
  final String? equipoId;
  final String motivo;
  final String? lugar;
  final EstadoCita estado;

  /// Mensaje de respuesta (aceptación, rechazo o cancelación).
  final String? respuesta;

  /// Contrapropuesta (rechazo) o propuesta de reagenda pendiente.
  final DateTime? propuestaFecha;
  final String? propuestaDeId;

  /// Citas recurrentes comparten el mismo identificador de serie.
  final String? serieId;

  /// Encuestas de cierre de cada parte (RN-09).
  final List<CierreCita> cierres;

  /// Alumnos que registraron asistencia escaneando el QR (RF-24).
  final List<String> asistentes;
  final String? qrToken;
  final DateTime? qrExpira;
  final String? creadoPor;
  final DateTime creadaEn;
  final DateTime actualizadaEn;

  /// Versión para control de concurrencia optimista (RNF-09).
  final int version;

  const Cita({
    required this.id,
    required this.solicitanteId,
    required this.alumnoIds,
    required this.profesorId,
    required this.fechaHora,
    required this.proposito,
    required this.contexto,
    required this.motivo,
    required this.creadaEn,
    required this.actualizadaEn,
    this.duracionMin = 30,
    this.propositoOtro,
    this.grupoId,
    this.ttId,
    this.equipoId,
    this.lugar,
    this.estado = EstadoCita.pendiente,
    this.respuesta,
    this.propuestaFecha,
    this.propuestaDeId,
    this.serieId,
    this.cierres = const [],
    this.asistentes = const [],
    this.qrToken,
    this.qrExpira,
    this.creadoPor,
    this.version = 0,
  });

  DateTime get fin => fechaHora.add(Duration(minutes: duracionMin));

  /// Alumnos + profesor.
  Set<String> get participantes => {...alumnoIds, solicitanteId, profesorId};

  bool esParticipante(String usuarioId) => participantes.contains(usuarioId);

  bool get esGrupal => alumnoIds.length > 1;

  String get propositoTexto => proposito == PropositoCita.otro &&
          (propositoOtro?.trim().isNotEmpty ?? false)
      ? propositoOtro!.trim()
      : proposito.etiqueta;

  CierreCita? cierreDe(String usuarioId) =>
      cierres.where((c) => c.usuarioId == usuarioId).firstOrNull;

  static const Object _sin = Object();

  Cita copyWith({
    DateTime? fechaHora,
    EstadoCita? estado,
    Object? respuesta = _sin,
    Object? propuestaFecha = _sin,
    Object? propuestaDeId = _sin,
    Object? lugar = _sin,
    List<CierreCita>? cierres,
    List<String>? asistentes,
    Object? qrToken = _sin,
    Object? qrExpira = _sin,
    DateTime? actualizadaEn,
    int? version,
  }) {
    return Cita(
      id: id,
      solicitanteId: solicitanteId,
      alumnoIds: alumnoIds,
      profesorId: profesorId,
      fechaHora: fechaHora ?? this.fechaHora,
      duracionMin: duracionMin,
      proposito: proposito,
      propositoOtro: propositoOtro,
      contexto: contexto,
      grupoId: grupoId,
      ttId: ttId,
      equipoId: equipoId,
      motivo: motivo,
      lugar: identical(lugar, _sin) ? this.lugar : lugar as String?,
      estado: estado ?? this.estado,
      respuesta:
          identical(respuesta, _sin) ? this.respuesta : respuesta as String?,
      propuestaFecha: identical(propuestaFecha, _sin)
          ? this.propuestaFecha
          : propuestaFecha as DateTime?,
      propuestaDeId: identical(propuestaDeId, _sin)
          ? this.propuestaDeId
          : propuestaDeId as String?,
      serieId: serieId,
      cierres: cierres ?? this.cierres,
      asistentes: asistentes ?? this.asistentes,
      qrToken: identical(qrToken, _sin) ? this.qrToken : qrToken as String?,
      qrExpira:
          identical(qrExpira, _sin) ? this.qrExpira : qrExpira as DateTime?,
      creadoPor: creadoPor,
      creadaEn: creadaEn,
      actualizadaEn: actualizadaEn ?? this.actualizadaEn,
      version: version ?? this.version,
    );
  }

  static String? _iso(DateTime? f) => f?.toUtc().toIso8601String();
  static DateTime? _fecha(Object? v) =>
      v == null ? null : DateTime.parse(v as String).toLocal();

  Map<String, dynamic> toJson() => {
        'id': id,
        'solicitante_id': solicitanteId,
        'alumno_ids': alumnoIds,
        'profesor_id': profesorId,
        'fecha_hora': _iso(fechaHora),
        'duracion_min': duracionMin,
        'proposito': proposito.name,
        'proposito_otro': propositoOtro,
        'contexto': contexto.name,
        'grupo_id': grupoId,
        'tt_id': ttId,
        'equipo_id': equipoId,
        'motivo': motivo,
        'lugar': lugar,
        'estado': estado.name,
        'respuesta': respuesta,
        'propuesta_fecha': _iso(propuestaFecha),
        'propuesta_de_id': propuestaDeId,
        'serie_id': serieId,
        'cierres': cierres.map((c) => c.toJson()).toList(),
        'asistentes': asistentes,
        'qr_token': qrToken,
        'qr_expira': _iso(qrExpira),
        'creado_por': creadoPor,
        'creada_en': _iso(creadaEn),
        'actualizada_en': _iso(actualizadaEn),
        'version': version,
      };

  factory Cita.fromJson(Map<String, dynamic> j) => Cita(
        id: j['id'] as String,
        solicitanteId: j['solicitante_id'] as String,
        alumnoIds: ((j['alumno_ids'] as List?) ?? const []).cast<String>(),
        profesorId: j['profesor_id'] as String,
        fechaHora: _fecha(j['fecha_hora'])!,
        duracionMin: (j['duracion_min'] as num?)?.toInt() ?? 30,
        proposito: PropositoCita.values.firstWhere(
          (p) => p.name == j['proposito'],
          orElse: () => PropositoCita.otro,
        ),
        propositoOtro: j['proposito_otro'] as String?,
        contexto: ContextoCita.values.firstWhere(
          (c) => c.name == j['contexto'],
          orElse: () => ContextoCita.otro,
        ),
        grupoId: j['grupo_id'] as String?,
        ttId: j['tt_id'] as String?,
        equipoId: j['equipo_id'] as String?,
        motivo: (j['motivo'] as String?) ?? '',
        lugar: j['lugar'] as String?,
        estado: EstadoCita.values.firstWhere(
          (e) => e.name == j['estado'],
          orElse: () => EstadoCita.pendiente,
        ),
        respuesta: j['respuesta'] as String?,
        propuestaFecha: _fecha(j['propuesta_fecha']),
        propuestaDeId: j['propuesta_de_id'] as String?,
        serieId: j['serie_id'] as String?,
        cierres: ((j['cierres'] as List?) ?? const [])
            .map((c) => CierreCita.fromJson(Map<String, dynamic>.from(c as Map)))
            .toList(),
        asistentes: ((j['asistentes'] as List?) ?? const []).cast<String>(),
        qrToken: j['qr_token'] as String?,
        qrExpira: _fecha(j['qr_expira']),
        creadoPor: j['creado_por'] as String?,
        creadaEn: _fecha(j['creada_en']) ?? DateTime.now(),
        actualizadaEn: _fecha(j['actualizada_en']) ?? DateTime.now(),
        version: (j['version'] as num?)?.toInt() ?? 0,
      );

  @override
  String toString() => 'Cita($id, ${estado.name}, $fechaHora)';
}
