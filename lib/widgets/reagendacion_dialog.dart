import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

class PropuestaHorario {
  final DateTime fechaHora;
  final String mensaje;

  const PropuestaHorario(this.fechaHora, this.mensaje);
}

Future<PropuestaHorario?> mostrarDialogoReagendacion(
  BuildContext context, {
  required DateTime fechaInicial,
  required String titulo,
}) async {
  final ahora = DateTime.now();
  var fecha = fechaInicial.isAfter(ahora)
      ? fechaInicial
      : ahora.add(const Duration(days: 1));
  final mensajeCtrl = TextEditingController();

  final resultado = await showDialog<PropuestaHorario>(
    context: context,
    builder: (dialogContext) => StatefulBuilder(
      builder: (context, setState) => AlertDialog(
        title: Text(titulo),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.calendar_today),
              title: Text(DateFormat('EEE d MMM · HH:mm').format(fecha)),
              onTap: () async {
                final dia = await showDatePicker(
                  context: context,
                  firstDate: DateTime.now(),
                  lastDate: DateTime.now().add(const Duration(days: 90)),
                  initialDate: fecha,
                );
                if (dia == null || !context.mounted) return;
                final hora = await showTimePicker(
                  context: context,
                  initialTime: TimeOfDay.fromDateTime(fecha),
                );
                if (hora == null) return;
                setState(() => fecha = DateTime(
                    dia.year, dia.month, dia.day, hora.hour, hora.minute));
              },
            ),
            TextField(
              controller: mensajeCtrl,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'Mensaje (opcional)',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(
              dialogContext,
              PropuestaHorario(fecha, mensajeCtrl.text.trim()),
            ),
            child: const Text('Enviar propuesta'),
          ),
        ],
      ),
    ),
  );
  mensajeCtrl.dispose();
  return resultado;
}
