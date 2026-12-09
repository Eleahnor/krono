import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/fechas.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/vistas_estado.dart';
import '../../../domain/models/social.dart';
import '../../citas/views/cita_detalle_view.dart';
import '../viewmodels/notificaciones_viewmodel.dart';

/// Bandeja interna de notificaciones del usuario (RF-21: avisos de citas,
/// solicitudes de amistad y equipos).
///
/// Cada aviso sin leer se distingue con icono, texto "Sin leer" y tipografía
/// en negritas, no solo con color (RNF-05/RNF-06). Al tocarlo se marca como
/// leído y, si pertenece a una cita, abre su detalle.
class NotificacionesView extends ConsumerWidget {
  const NotificacionesView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final valor = ref.watch(notificacionesProvider);
    final noLeidas = ref.watch(noLeidasProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Notificaciones'),
        actions: [
          IconButton(
            tooltip: 'Marcar todas como leídas',
            icon: const Icon(Icons.done_all),
            onPressed: noLeidas == 0
                ? null
                : () => Avisos.ejecutar(
                    context,
                    () => ref.read(notificacionesProvider.notifier).marcarTodas(),
                    exito: 'Todas las notificaciones están leídas.',
                  ),
          ),
        ],
      ),
      body: AsyncVista<List<Notificacion>>(
        valor: valor,
        reintentar: () => ref.invalidate(notificacionesProvider),
        datos: (lista) {
          if (lista.isEmpty) {
            return const VistaVacia(
              icono: Icons.notifications_none_outlined,
              titulo: 'Estás al día',
              mensaje:
                  'Aquí verás los avisos de tus citas, solicitudes de amistad '
                  'y equipos de clase.',
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.only(top: 8, bottom: 24),
            itemCount: lista.length + 1,
            separatorBuilder: (_, i) => i == 0 ? const SizedBox.shrink() : const Divider(height: 1),
            itemBuilder: (context, i) {
              if (i == 0) return _Resumen(noLeidas: noLeidas, total: lista.length);
              final n = lista[i - 1];
              return _NotificacionTile(notificacion: n, onTap: () => _abrir(context, ref, n));
            },
          );
        },
      ),
    );
  }

  /// Marca la notificación como leída y abre la cita relacionada, si existe.
  Future<void> _abrir(BuildContext context, WidgetRef ref, Notificacion n) async {
    await Avisos.ejecutar(context, () => ref.read(notificacionesProvider.notifier).marcarLeida(n));
    final citaId = n.citaId;
    if (citaId == null || !context.mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => CitaDetalleView(citaId: citaId)),
    );
  }
}

/// Encabezado con el conteo de avisos pendientes.
class _Resumen extends StatelessWidget {
  final int noLeidas;
  final int total;

  const _Resumen({required this.noLeidas, required this.total});

  @override
  Widget build(BuildContext context) {
    final texto = noLeidas == 0
        ? 'Leíste todas tus notificaciones'
        : noLeidas == 1
        ? '1 notificación sin leer de $total'
        : '$noLeidas notificaciones sin leer de $total';
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: Semantics(
        liveRegion: true,
        child: Row(
          children: [
            Icon(
              noLeidas == 0 ? Icons.mark_email_read_outlined : Icons.mark_email_unread_outlined,
              size: 20,
              color: context.colors.onSurfaceVariant,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                texto,
                style: context.textos.labelLarge?.copyWith(color: context.colors.onSurfaceVariant),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Fila de una notificación con su estado de lectura.
class _NotificacionTile extends StatelessWidget {
  final Notificacion notificacion;
  final VoidCallback onTap;

  const _NotificacionTile({required this.notificacion, required this.onTap});

  String _cuando(DateTime f) {
    final diff = DateTime.now().difference(f);
    if (!diff.isNegative && diff.inMinutes < 1) return 'Justo ahora';
    final texto = Fechas.relativa(f);
    return texto[0].toUpperCase() + texto.substring(1);
  }

  @override
  Widget build(BuildContext context) {
    final n = notificacion;
    final sinLeer = !n.leida;
    final colors = context.colors;
    final tieneCita = n.citaId != null;

    // Se fusiona en un solo nodo para que el lector de pantalla anuncie
    // título, mensaje, fecha y estado "Sin leer" juntos.
    return MergeSemantics(
      child: ListTile(
        onTap: onTap,
        tileColor: sinLeer ? colors.secondaryContainer.withValues(alpha: .35) : null,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        leading: CircleAvatar(
          backgroundColor: sinLeer ? colors.primaryContainer : colors.surfaceContainerHighest,
          foregroundColor: sinLeer ? colors.onPrimaryContainer : colors.onSurfaceVariant,
          child: Icon(
            tieneCita
                ? (sinLeer ? Icons.event_note : Icons.event_note_outlined)
                : (sinLeer ? Icons.notifications_active : Icons.notifications_none_outlined),
          ),
        ),
        title: Text(
          n.titulo,
          style: context.textos.titleSmall?.copyWith(
            fontWeight: sinLeer ? FontWeight.w700 : FontWeight.w400,
          ),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 2),
            Text(n.mensaje, style: context.textos.bodyMedium),
            const SizedBox(height: 6),
            Wrap(
              spacing: 12,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.schedule, size: 14, color: colors.onSurfaceVariant),
                    const SizedBox(width: 4),
                    Text(
                      _cuando(n.creadaEn),
                      style: context.textos.labelSmall?.copyWith(color: colors.onSurfaceVariant),
                    ),
                  ],
                ),
                if (sinLeer)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.fiber_manual_record, size: 12, color: colors.primary),
                      const SizedBox(width: 4),
                      Text(
                        'Sin leer',
                        style: context.textos.labelSmall?.copyWith(
                          color: colors.primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                if (tieneCita)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.open_in_new, size: 14, color: colors.onSurfaceVariant),
                      const SizedBox(width: 4),
                      Text(
                        'Ver cita',
                        style: context.textos.labelSmall?.copyWith(color: colors.onSurfaceVariant),
                      ),
                    ],
                  ),
              ],
            ),
          ],
        ),
        trailing: tieneCita ? const Icon(Icons.chevron_right) : null,
      ),
    );
  }
}
