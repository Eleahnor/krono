import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:intl/intl.dart';
import 'package:timezone/data/latest.dart' as timezone_data;
import 'package:timezone/timezone.dart' as timezone;
import '../models/cita.dart';
import 'notificacion_service.dart';

class RecordatorioService {
  static const intervalos = <({Duration antes, String etiqueta})>[
    (antes: Duration(days: 7), etiqueta: 'en una semana'),
    (antes: Duration(days: 1), etiqueta: 'mañana'),
    (antes: Duration(minutes: 30), etiqueta: 'en 30 minutos'),
  ];

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  final Map<int, Timer> _temporizadores = {};
  final Set<int> _idsProgramados = {};
  bool _plataformaNativa = false;
  bool _permisoSolicitado = false;

  Future<void> init() async {
    timezone_data.initializeTimeZones();
    _plataformaNativa =
        !kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.android ||
            defaultTargetPlatform == TargetPlatform.iOS);
    if (!_plataformaNativa) return;

    final zona = await FlutterTimezone.getLocalTimezone();
    timezone.setLocalLocation(timezone.getLocation(zona.identifier));
    final initialized = await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
    );
    if (initialized != true) {
      throw StateError('No se pudo inicializar el servicio de notificaciones.');
    }
    await _plugin.cancelAllPendingNotifications();
  }

  Future<void> sincronizarCitas(
    List<Cita> citas,
    NotificacionService notificaciones, {
    bool solicitarPermiso = true,
  }) async {
    for (final timer in _temporizadores.values) {
      timer.cancel();
    }
    _temporizadores.clear();

    if (_plataformaNativa) {
      for (final id in _idsProgramados) {
        await _plugin.cancel(id: id);
      }
      _idsProgramados.clear();
    }

    for (final cita in citas) {
      if (cita.estado != EstadoCita.aceptada) continue;
      for (final intervalo in intervalos) {
        final fechaRecordatorio = cita.fechaHora.subtract(intervalo.antes);
        final ahora = DateTime.now();
        final id = _idPara('${cita.id}_${intervalo.antes.inMinutes}');
        final participantes = {...cita.participantes, cita.profesorId};
        final detalle = _detalle(cita, intervalo.etiqueta);
        if (!fechaRecordatorio.isAfter(ahora)) continue;

        _temporizadores[id] = Timer(fechaRecordatorio.difference(ahora), () {
          _crearNotificaciones(
            notificaciones,
            participantes,
            cita,
            intervalo.antes,
            detalle,
          );
          _temporizadores.remove(id);
        });

        if (_plataformaNativa) {
          if (solicitarPermiso) await _solicitarPermiso();
          await _plugin.zonedSchedule(
            id: id,
            scheduledDate: timezone.TZDateTime.from(
              fechaRecordatorio,
              timezone.local,
            ),
            title: 'Recordatorio de cita',
            body: detalle,
            notificationDetails: const NotificationDetails(
              android: AndroidNotificationDetails(
                'krono_citas',
                'Recordatorios de citas',
                channelDescription: 'Avisos antes de las citas confirmadas',
                importance: Importance.high,
                priority: Priority.high,
              ),
              iOS: DarwinNotificationDetails(),
            ),
            androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
            payload: cita.id,
          );
          _idsProgramados.add(id);
        }
      }
    }
  }

  void _crearNotificaciones(
    NotificacionService notificaciones,
    Set<String> participantes,
    Cita cita,
    Duration antes,
    String detalle,
  ) {
    for (final usuarioId in participantes) {
      notificaciones.agregar(
        id: 'REM_${cita.id}_${antes.inMinutes}_$usuarioId',
        usuarioId: usuarioId,
        citaId: cita.id,
        titulo: 'Recordatorio de cita',
        mensaje: detalle,
      );
    }
  }

  Future<void> _solicitarPermiso() async {
    if (_permisoSolicitado) return;
    _permisoSolicitado = true;
    if (defaultTargetPlatform == TargetPlatform.android) {
      await _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >()
          ?.requestNotificationsPermission();
    } else if (defaultTargetPlatform == TargetPlatform.iOS) {
      await _plugin
          .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin
          >()
          ?.requestPermissions(alert: true, badge: true, sound: true);
    }
  }

  String _detalle(Cita cita, String cuando) {
    final fecha = DateFormat('d MMM · HH:mm').format(cita.fechaHora);
    final quien = cita.equipoId == null ? 'Tu cita' : 'Cita de equipo';
    return '$quien ${cita.motivo} es $cuando ($fecha).';
  }

  int _idPara(String valor) {
    var hash = 0;
    for (final unit in valor.codeUnits) {
      hash = (hash * 31 + unit) & 0x7fffffff;
    }
    return hash;
  }

  void dispose() {
    for (final timer in _temporizadores.values) {
      timer.cancel();
    }
  }
}
