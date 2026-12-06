import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/notificacion_service.dart';
import '../screens/notificaciones_screen.dart';

class NotificationBell extends StatelessWidget {
  final String usuarioId;

  const NotificationBell({super.key, required this.usuarioId});

  @override
  Widget build(BuildContext context) {
    final pendientes =
        context.watch<NotificacionService>().noLeidasDe(usuarioId);

    return IconButton(
      tooltip: 'Notificaciones',
      onPressed: () => Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => NotificacionesScreen(usuarioId: usuarioId),
        ),
      ),
      icon: Badge(
        isLabelVisible: pendientes > 0,
        label: Text(pendientes > 99 ? '99+' : '$pendientes'),
        child: const Icon(Icons.notifications_outlined),
      ),
    );
  }
}
