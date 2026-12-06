class Notificacion {
  final String id;
  final String usuarioId;
  final String citaId;
  final String titulo;
  final String mensaje;
  final DateTime creadaEn;
  final bool leida;

  const Notificacion({
    required this.id,
    required this.usuarioId,
    required this.citaId,
    required this.titulo,
    required this.mensaje,
    required this.creadaEn,
    this.leida = false,
  });

  Notificacion copyWith({bool? leida}) => Notificacion(
    id: id,
    usuarioId: usuarioId,
    citaId: citaId,
    titulo: titulo,
    mensaje: mensaje,
    creadaEn: creadaEn,
    leida: leida ?? this.leida,
  );

  Map<String, dynamic> toMap() => {
    'id': id,
    'usuarioId': usuarioId,
    'citaId': citaId,
    'titulo': titulo,
    'mensaje': mensaje,
    'creadaEn': creadaEn.toIso8601String(),
    'leida': leida,
  };

  factory Notificacion.fromMap(Map<String, dynamic> map) => Notificacion(
    id: map['id'] as String,
    usuarioId: map['usuarioId'] as String,
    citaId: map['citaId'] as String,
    titulo: map['titulo'] as String,
    mensaje: map['mensaje'] as String,
    creadaEn: DateTime.parse(map['creadaEn'] as String),
    leida: map['leida'] as bool? ?? false,
  );
}
