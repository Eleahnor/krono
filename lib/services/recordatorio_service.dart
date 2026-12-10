import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../core/utils/fechas.dart';
import '../domain/models/cita.dart';
import '../domain/models/social.dart';

/// Recordatorio que se mostró mientras la app estaba abierta; se guarda
/// también en la bandeja interna de notificaciones.
typedef AlDispararRecordatorio = void Function(Cita cita, String detalle, int minutosAntes);

/// Programa notificaciones locales para las citas aceptadas (RF-21).
abstract class Recordatorios {
  /// Avisos por defecto: 1 semana y 1 día antes.
  static const porDefectoMinutos = [7 * 24 * 60, 24 * 60];

  Future<void> sincronizar({
    required String usuarioId,
    required List<Cita> citas,
    required List<AlertaPersonalizada> alertas,
  });

  Future<void> cancelarTodo();
}

/// Implementación vacía para pruebas y plataformas sin notificaciones.
class RecordatoriosNoop implements Recordatorios {
  const RecordatoriosNoop();

  @override
  Future<void> sincronizar({
    required String usuarioId,
    required List<Cita> citas,
    required List<AlertaPersonalizada> alertas,
  }) async {}

  @override
  Future<void> cancelarTodo() async {}
}

/// Implementación con `flutter_local_notifications` (Android).
class RecordatorioService implements Recordatorios {
  final FlutterLocalNotificationsPlugin _plugin = FlutterLocalNotificationsPlugin();
  final Set<int> _programados = {};
  final Map<int, Timer> _temporizadores = {};
  AlDispararRecordatorio? alDisparar;
  bool _permisoSolicitado = false;

  /// Las sincronizaciones llegan seguidas (cada cambio de datos); se ejecutan
  /// una tras otra para no modificar `_programados` mientras se recorre.
  Future<void> _cola = Future.value();

  Future<void> _enCola(Future<void> Function() tarea) {
    final r = _cola.then((_) => tarea());
    _cola = r.catchError((_) {});
    return r;
  }

  Future<void> init() async {
    tz_data.initializeTimeZones();
    final zona = await FlutterTimezone.getLocalTimezone();
    tz.setLocalLocation(tz.getLocation(zona.identifier));
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      ),
    );
  }

  @override
  Future<void> sincronizar({
    required String usuarioId,
    required List<Cita> citas,
    required List<AlertaPersonalizada> alertas,
  }) =>
      _enCola(() => _sincronizar(usuarioId, citas, alertas));

  Future<void> _sincronizar(String usuarioId, List<Cita> citas, List<AlertaPersonalizada> alertas) async {
    await _cancelarTodo();
    final ahora = DateTime.now();
    for (final cita in citas) {
      if (cita.estado != EstadoCita.aceptada || !cita.esParticipante(usuarioId)) continue;
      final minutos = {
        ...Recordatorios.porDefectoMinutos,
        ...alertas
            .where((a) => a.citaId == cita.id && a.usuarioId == usuarioId)
            .map((a) => a.minutosAntes),
      };
      for (final m in minutos) {
        final cuando = cita.fechaHora.subtract(Duration(minutes: m));
        if (!cuando.isAfter(ahora)) continue;
        final id = _idPara('${cita.id}_$m');
        final detalle = _detalle(cita, m);

        // Mientras la app está abierta también se agrega a la bandeja interna.
        _temporizadores[id] = Timer(cuando.difference(ahora), () {
          alDisparar?.call(cita, detalle, m);
          _temporizadores.remove(id);
        });

        await _solicitarPermiso();
        await _plugin.zonedSchedule(
          id: id,
          scheduledDate: tz.TZDateTime.from(cuando, tz.local),
          title: 'Recordatorio de cita',
          body: detalle,
          notificationDetails: const NotificationDetails(
            android: AndroidNotificationDetails(
              'escomeet_citas',
              'Recordatorios de citas',
              channelDescription: 'Avisos antes de las citas confirmadas',
              importance: Importance.high,
              priority: Priority.high,
            ),
          ),
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          payload: cita.id,
        );
        _programados.add(id);
      }
    }
  }

  @override
  Future<void> cancelarTodo() => _enCola(_cancelarTodo);

  Future<void> _cancelarTodo() async {
    for (final t in _temporizadores.values) {
      t.cancel();
    }
    _temporizadores.clear();
    final ids = [..._programados];
    _programados.clear();
    for (final id in ids) {
      await _plugin.cancel(id: id);
    }
  }

  Future<void> _solicitarPermiso() async {
    if (_permisoSolicitado) return;
    _permisoSolicitado = true;
    try {
      await _plugin
          .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
          ?.requestNotificationsPermission();
    } catch (e) {
      debugPrint('Permiso de notificaciones no disponible: $e');
    }
  }

  static String _detalle(Cita cita, int minutos) {
    final cuando = switch (minutos) {
      >= 7 * 24 * 60 => 'en una semana',
      >= 24 * 60 => minutos == 24 * 60 ? 'mañana' : 'en ${minutos ~/ 1440} días',
      >= 60 => 'en ${minutos ~/ 60} h',
      _ => 'en $minutos min',
    };
    return '${cita.propositoTexto} $cuando (${Fechas.corta(cita.fechaHora)}).';
  }

  static int _idPara(String valor) {
    var hash = 0;
    for (final u in valor.codeUnits) {
      hash = (hash * 31 + u) & 0x7fffffff;
    }
    return hash;
  }
}
