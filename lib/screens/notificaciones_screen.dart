import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../models/notificacion.dart';
import '../services/notificacion_service.dart';

class NotificacionesScreen extends StatelessWidget {
  final String usuarioId;

  const NotificacionesScreen({super.key, required this.usuarioId});

  @override
  Widget build(BuildContext context) {
    final servicio = context.watch<NotificacionService>();
    final notificaciones = servicio.deUsuario(usuarioId);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Notificaciones'),
        actions: [
          TextButton(
            onPressed: servicio.noLeidasDe(usuarioId) == 0
                ? null
                : () => servicio.marcarTodasLeidas(usuarioId),
            child: const Text('Marcar todas leídas'),
          ),
        ],
      ),
      body: notificaciones.isEmpty
          ? const Center(child: Text('Aún no tienes notificaciones'))
          : ListView.separated(
              padding: const EdgeInsets.all(12),
              itemCount: notificaciones.length,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (context, index) {
                final n = notificaciones[index];
                return _NotificacionTile(
                  notificacion: n,
                  onTap: () => servicio.marcarLeida(n.id, usuarioId),
                );
              },
            ),
    );
  }
}

class _NotificacionTile extends StatelessWidget {
  final Notificacion notificacion;
  final VoidCallback onTap;

  const _NotificacionTile({
    required this.notificacion,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ListTile(
        onTap: onTap,
        leading: Icon(
          notificacion.leida
              ? Icons.notifications_none
              : Icons.notifications_active,
        ),
        title: Text(
          notificacion.titulo,
          style: TextStyle(
            fontWeight:
                notificacion.leida ? FontWeight.normal : FontWeight.bold,
          ),
        ),
        subtitle: Text(
          '${notificacion.mensaje}\n'
          '${DateFormat('d MMM · HH:mm').format(notificacion.creadaEn)}',
        ),
        isThreeLine: true,
        trailing: notificacion.leida
            ? null
            : const Icon(Icons.circle, size: 10, color: Colors.blue),
      ),
    );
  }
}
