import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/notificacion.dart';

class NotificacionService extends ChangeNotifier {
  static const _storageKey = 'krono_notificaciones_v1';
  final List<Notificacion> _notificaciones = [];
  int _siguienteId = 0;

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    final stored = prefs.getString(_storageKey);
    if (stored == null) return;
    final decoded = jsonDecode(stored) as List;
    _notificaciones
      ..clear()
      ..addAll(
        decoded.map(
          (value) => Notificacion.fromMap(value as Map<String, dynamic>),
        ),
      );
  }

  List<Notificacion> deUsuario(String usuarioId) =>
      _notificaciones.where((n) => n.usuarioId == usuarioId).toList()
        ..sort((a, b) => b.creadaEn.compareTo(a.creadaEn));

  int noLeidasDe(String usuarioId) =>
      _notificaciones.where((n) => n.usuarioId == usuarioId && !n.leida).length;

  void agregar({
    required String usuarioId,
    required String citaId,
    required String titulo,
    required String mensaje,
    String? id,
  }) {
    final notificationId =
        id ??
        'N${DateTime.now().microsecondsSinceEpoch}_${usuarioId}_${_siguienteId++}';
    if (_notificaciones.any((n) => n.id == notificationId)) return;
    _notificaciones.insert(
      0,
      Notificacion(
        id: notificationId,
        usuarioId: usuarioId,
        citaId: citaId,
        titulo: titulo,
        mensaje: mensaje,
        creadaEn: DateTime.now(),
      ),
    );
    _guardar();
    notifyListeners();
  }

  void marcarLeida(String id, String usuarioId) {
    final i = _notificaciones.indexWhere(
      (n) => n.id == id && n.usuarioId == usuarioId,
    );
    if (i < 0 || _notificaciones[i].leida) return;
    _notificaciones[i] = _notificaciones[i].copyWith(leida: true);
    _guardar();
    notifyListeners();
  }

  void marcarTodasLeidas(String usuarioId) {
    var cambio = false;
    for (var i = 0; i < _notificaciones.length; i++) {
      final n = _notificaciones[i];
      if (n.usuarioId == usuarioId && !n.leida) {
        _notificaciones[i] = n.copyWith(leida: true);
        cambio = true;
      }
    }
    if (cambio) {
      _guardar();
      notifyListeners();
    }
  }

  Future<void> _guardar() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _storageKey,
        jsonEncode(_notificaciones.map((n) => n.toMap()).toList()),
      );
    } catch (error, stackTrace) {
      debugPrint(
        'No se pudieron guardar las notificaciones: $error\n$stackTrace',
      );
    }
  }
}
