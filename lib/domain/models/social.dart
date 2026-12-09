/// Modelos de comunidad: notificaciones, amistades, equipos de clase y
/// alertas personalizadas.
library;

class Notificacion {
  final String id;
  final String usuarioId;
  final String? citaId;
  final String titulo;
  final String mensaje;
  final DateTime creadaEn;
  final bool leida;

  const Notificacion({
    required this.id,
    required this.usuarioId,
    required this.titulo,
    required this.mensaje,
    required this.creadaEn,
    this.citaId,
    this.leida = false,
  });

  Notificacion marcarLeida() => Notificacion(
        id: id,
        usuarioId: usuarioId,
        citaId: citaId,
        titulo: titulo,
        mensaje: mensaje,
        creadaEn: creadaEn,
        leida: true,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'usuario_id': usuarioId,
        'cita_id': citaId,
        'titulo': titulo,
        'mensaje': mensaje,
        'creada_en': creadaEn.toUtc().toIso8601String(),
        'leida': leida,
      };

  factory Notificacion.fromJson(Map<String, dynamic> j) => Notificacion(
        id: j['id'] as String,
        usuarioId: j['usuario_id'] as String,
        citaId: j['cita_id'] as String?,
        titulo: j['titulo'] as String,
        mensaje: j['mensaje'] as String,
        creadaEn: DateTime.parse(j['creada_en'] as String).toLocal(),
        leida: (j['leida'] as bool?) ?? false,
      );
}

enum EstadoAmistad { pendiente, aceptada, rechazada }

class Amistad {
  final String id;
  final String deId;
  final String paraId;
  final EstadoAmistad estado;

  const Amistad({
    required this.id,
    required this.deId,
    required this.paraId,
    this.estado = EstadoAmistad.pendiente,
  });

  bool involucra(String a) => deId == a || paraId == a;
  String otro(String yo) => deId == yo ? paraId : deId;

  Amistad conEstado(EstadoAmistad e) =>
      Amistad(id: id, deId: deId, paraId: paraId, estado: e);

  Map<String, dynamic> toJson() =>
      {'id': id, 'de_id': deId, 'para_id': paraId, 'estado': estado.name};

  factory Amistad.fromJson(Map<String, dynamic> j) => Amistad(
        id: j['id'] as String,
        deId: j['de_id'] as String,
        paraId: j['para_id'] as String,
        estado: EstadoAmistad.values.firstWhere(
          (e) => e.name == j['estado'],
          orElse: () => EstadoAmistad.pendiente,
        ),
      );
}

/// Equipo de trabajo de una materia (citas de equipo de clase).
class Equipo {
  final String id;
  final String nombre;
  final String materiaId;
  final String liderId;
  final List<String> integranteIds;

  const Equipo({
    required this.id,
    required this.nombre,
    required this.materiaId,
    required this.liderId,
    required this.integranteIds,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'nombre': nombre,
        'materia_id': materiaId,
        'lider_id': liderId,
        'integrante_ids': integranteIds,
      };

  factory Equipo.fromJson(Map<String, dynamic> j) => Equipo(
        id: j['id'] as String,
        nombre: j['nombre'] as String,
        materiaId: j['materia_id'] as String,
        liderId: j['lider_id'] as String,
        integranteIds: ((j['integrante_ids'] as List?) ?? const []).cast<String>(),
      );
}

/// Alerta adicional que un usuario agrega a una cita (RF-21).
class AlertaPersonalizada {
  final String id;
  final String citaId;
  final String usuarioId;
  final int minutosAntes;

  const AlertaPersonalizada({
    required this.id,
    required this.citaId,
    required this.usuarioId,
    required this.minutosAntes,
  });

  String get etiqueta {
    if (minutosAntes % 1440 == 0) {
      final d = minutosAntes ~/ 1440;
      return '$d ${d == 1 ? 'día' : 'días'} antes';
    }
    if (minutosAntes % 60 == 0) {
      final h = minutosAntes ~/ 60;
      return '$h ${h == 1 ? 'hora' : 'horas'} antes';
    }
    return '$minutosAntes min antes';
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'cita_id': citaId,
        'usuario_id': usuarioId,
        'minutos_antes': minutosAntes,
      };

  factory AlertaPersonalizada.fromJson(Map<String, dynamic> j) =>
      AlertaPersonalizada(
        id: j['id'] as String,
        citaId: j['cita_id'] as String,
        usuarioId: j['usuario_id'] as String,
        minutosAntes: (j['minutos_antes'] as num).toInt(),
      );
}
