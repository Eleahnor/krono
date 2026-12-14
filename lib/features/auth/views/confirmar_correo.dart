import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/feedback.dart';
import '../viewmodels/sesion_viewmodel.dart';

/// Diálogo "Confirma tu correo" (RN-04): se muestra al registrarse y al
/// intentar entrar con una cuenta sin confirmar. Permite reenviar el enlace.
Future<void> mostrarConfirmarCorreo(
  BuildContext context,
  WidgetRef ref, {
  required String correo,
  required String mensaje,
}) =>
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: const Icon(Icons.mark_email_unread_outlined),
        title: const Text('Confirma tu correo'),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(mensaje),
          const SizedBox(height: 12),
          Text(
            'Por seguridad, ninguna cuenta puede usarse hasta confirmar su correo.',
            style: ctx.textos.bodySmall?.copyWith(color: ctx.colors.onSurfaceVariant),
          ),
        ]),
        actions: [
          if (correo.isNotEmpty)
            TextButton(
              onPressed: () => Avisos.ejecutar(
                ctx,
                () => ref.read(sesionProvider.notifier).reenviarConfirmacion(correo),
                exito: 'Te enviamos un nuevo enlace a $correo',
              ),
              child: const Text('Reenviar correo'),
            ),
          FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('Entendido')),
        ],
      ),
    );
