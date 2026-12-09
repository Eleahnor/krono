import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../errors/app_exception.dart';
import '../theme/app_theme.dart';

/// Mensajes, confirmaciones y vibración sutil (lineamientos de diseño).
class Avisos {
  const Avisos._();

  static void exito(BuildContext context, String mensaje) {
    HapticFeedback.lightImpact();
    _mostrar(context, mensaje, Icons.check_circle_outline, context.palette.exito);
  }

  static void info(BuildContext context, String mensaje) =>
      _mostrar(context, mensaje, Icons.info_outline, context.palette.info);

  static void error(BuildContext context, Object error) {
    HapticFeedback.heavyImpact();
    _mostrar(context, mensajeDeError(error), Icons.error_outline, context.colors.error);
  }

  static void _mostrar(BuildContext context, String mensaje, IconData icono, Color color) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;
    messenger
      ..clearSnackBars()
      ..showSnackBar(SnackBar(
        content: Row(children: [
          Icon(icono, color: color),
          const SizedBox(width: 12),
          Expanded(child: Text(mensaje)),
        ]),
      ));
  }

  /// Ejecuta una acción mostrando el resultado al usuario. Devuelve `true`
  /// si terminó sin errores.
  static Future<bool> ejecutar(
    BuildContext context,
    Future<void> Function() accion, {
    String? exito,
  }) async {
    try {
      await accion();
      if (exito != null && context.mounted) Avisos.exito(context, exito);
      return true;
    } catch (e) {
      if (context.mounted) Avisos.error(context, e);
      return false;
    }
  }

  /// Confirmación antes de acciones destructivas (RF-27).
  static Future<bool> confirmar(
    BuildContext context, {
    required String titulo,
    required String mensaje,
    String confirmar = 'Confirmar',
    bool destructiva = true,
  }) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: Icon(destructiva ? Icons.warning_amber_rounded : Icons.help_outline),
        title: Text(titulo),
        content: Text(mensaje),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(
            style: destructiva
                ? FilledButton.styleFrom(
                    backgroundColor: ctx.colors.error,
                    foregroundColor: ctx.colors.onError,
                  )
                : null,
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(confirmar),
          ),
        ],
      ),
    );
    return ok ?? false;
  }

  /// Pide un texto opcional (motivo de rechazo, cancelación, etc.).
  static Future<String?> pedirTexto(
    BuildContext context, {
    required String titulo,
    String etiqueta = 'Mensaje (opcional)',
    String confirmar = 'Enviar',
  }) async {
    final ctrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(titulo),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          maxLines: 3,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(labelText: etiqueta),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(confirmar)),
        ],
      ),
    );
    final texto = ctrl.text;
    ctrl.dispose();
    return ok == true ? texto : null;
  }

  /// Selector de fecha y hora (dentro del semestre: 180 días).
  static Future<DateTime?> elegirFechaHora(
    BuildContext context, {
    DateTime? inicial,
    String? ayuda,
  }) async {
    final ahora = DateTime.now();
    final base = inicial ?? ahora.add(const Duration(days: 1));
    final dia = await showDatePicker(
      context: context,
      helpText: ayuda,
      firstDate: ahora,
      lastDate: ahora.add(const Duration(days: 180)),
      initialDate: base.isBefore(ahora) ? ahora : base,
    );
    if (dia == null || !context.mounted) return null;
    final hora = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(base));
    if (hora == null) return null;
    return DateTime(dia.year, dia.month, dia.day, hora.hour, hora.minute);
  }
}
