import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../core/constants/colors.dart';
import '../core/utils/campus.dart';
import '../core/utils/snack.dart';
import '../models/cita.dart';
import '../models/usuario.dart';
import '../services/auth_service.dart';
import '../services/cita_service.dart';
import '../services/horario_service.dart';
import '../widgets/estado_chip.dart';
import '../widgets/notification_bell.dart';
import '../widgets/reagendacion_dialog.dart';

class CitasScreen extends StatelessWidget {
  const CitasScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final usuario = context.watch<AuthService>().actual!;
    final citas = context.watch<CitaService>().citasDeAlumno(usuario.id);
    final horario = context.read<HorarioService>();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Mis citas'),
        actions: [NotificationBell(usuarioId: usuario.id)],
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: KronoColors.primary,
        onPressed: () => _nuevaCita(context, usuario.id),
        icon: const Icon(Icons.add),
        label: const Text('Nueva cita'),
      ),
      body: citas.isEmpty
          ? const Center(child: Text('Aún no tienes citas'))
          : ListView.builder(
              padding: const EdgeInsets.all(12),
              itemCount: citas.length,
              itemBuilder: (context, i) {
                final cita = citas[i];
                final materia = horario.materiaDeGrupo(cita.grupoId);
                final profesor = horario.profesorDeGrupo(cita.grupoId);
                final grupo = horario.grupoDe(cita.grupoId);
                final servicio = context.read<CitaService>();
                return Card(
                  margin: const EdgeInsets.only(bottom: 12),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                materia.nombre,
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                            ),
                            EstadoChip(estado: cita.estado),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(profesor.nombre),
                        Text(
                          '${grupo.carrera.codigo} · ${grupo.semestre}º semestre · '
                          'Salón ${descripcionSalon(grupo.salon)}',
                        ),
                        Text(
                          'Fecha: ${DateFormat('EEE d MMM · HH:mm').format(cita.fechaHora)}',
                        ),
                        Text('Motivo: ${cita.motivo}'),
                        if (cita.respuestaProfesor != null)
                          Text('Respuesta: ${cita.respuestaProfesor}'),
                        if (cita.fechaHoraPropuesta != null) ...[
                          const Divider(),
                          Text(
                            'Horario propuesto: ${DateFormat('EEE d MMM · HH:mm').format(cita.fechaHoraPropuesta!)}',
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          if (cita.mensajeReagendacion?.isNotEmpty == true)
                            Text(cita.mensajeReagendacion!),
                        ],
                        const SizedBox(height: 8),
                        if (cita.estado ==
                            EstadoCita.reagendacionPendienteProfesor)
                          Wrap(
                            spacing: 8,
                            runSpacing: 4,
                            children: [
                              FilledButton.icon(
                                icon: const Icon(Icons.check),
                                label: const Text('Aceptar horario'),
                                onPressed: () => _responderReagendacion(
                                  context,
                                  servicio.aceptarReagendacion(
                                    citaId: cita.id,
                                    respondedorId: usuario.id,
                                  ),
                                ),
                              ),
                              OutlinedButton.icon(
                                icon: const Icon(Icons.close),
                                label: const Text('Rechazar'),
                                onPressed: () => _responderReagendacion(
                                  context,
                                  servicio.rechazarReagendacion(
                                    citaId: cita.id,
                                    respondedorId: usuario.id,
                                  ),
                                ),
                              ),
                              TextButton.icon(
                                icon: const Icon(Icons.edit_calendar_outlined),
                                label: const Text('Proponer otro horario'),
                                onPressed: () =>
                                    _proponerHorario(context, cita, usuario.id),
                              ),
                            ],
                          )
                        else if (cita.estado ==
                            EstadoCita.reagendacionPendienteAlumno)
                          Align(
                            alignment: Alignment.centerLeft,
                            child: TextButton.icon(
                              icon: const Icon(Icons.edit_calendar_outlined),
                              label: const Text('Modificar mi propuesta'),
                              onPressed: () =>
                                  _proponerHorario(context, cita, usuario.id),
                            ),
                          )
                        else if (cita.estado == EstadoCita.aceptada)
                          Wrap(
                            spacing: 8,
                            children: [
                              TextButton.icon(
                                icon: const Icon(Icons.event_repeat),
                                label: const Text(
                                  'Solicitar cambio de horario',
                                ),
                                onPressed: () =>
                                    _proponerHorario(context, cita, usuario.id),
                              ),
                              TextButton.icon(
                                style: TextButton.styleFrom(
                                  foregroundColor: KronoColors.error,
                                ),
                                icon: const Icon(Icons.event_busy),
                                label: const Text('Cancelar cita'),
                                onPressed: () {
                                  final error = servicio.cancelarPorAlumno(
                                    cita.id,
                                    usuario.id,
                                  );
                                  if (error != null) {
                                    Snack.error(context, error);
                                  } else {
                                    Snack.ok(context, 'Cita cancelada.');
                                  }
                                },
                              ),
                            ],
                          )
                        else if (cita.estado == EstadoCita.pendiente)
                          Align(
                            alignment: Alignment.centerLeft,
                            child: TextButton.icon(
                              style: TextButton.styleFrom(
                                foregroundColor: KronoColors.error,
                              ),
                              icon: const Icon(Icons.event_busy),
                              label: const Text('Cancelar solicitud'),
                              onPressed: () {
                                final error = servicio.cancelarPorAlumno(
                                  cita.id,
                                  usuario.id,
                                );
                                if (error != null) {
                                  Snack.error(context, error);
                                } else {
                                  Snack.ok(context, 'Solicitud cancelada.');
                                }
                              },
                            ),
                          ),
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }

  Future<void> _proponerHorario(
    BuildContext context,
    Cita cita,
    String usuarioId,
  ) async {
    final propuesta = await mostrarDialogoReagendacion(
      context,
      fechaInicial: cita.fechaHoraPropuesta ?? cita.fechaHora,
      titulo: 'Proponer nuevo horario',
    );
    if (propuesta == null || !context.mounted) return;
    final error = context.read<CitaService>().proponerReagendacion(
      citaId: cita.id,
      solicitanteId: usuarioId,
      fechaHora: propuesta.fechaHora,
      mensaje: propuesta.mensaje,
    );
    if (error != null) {
      Snack.error(context, error);
    } else {
      Snack.ok(context, 'Propuesta enviada al profesor.');
    }
  }

  void _responderReagendacion(BuildContext context, String? error) {
    if (error != null) {
      Snack.error(context, error);
    } else {
      Snack.ok(context, 'Tu respuesta fue enviada.');
    }
  }

  Future<void> _nuevaCita(BuildContext context, String alumnoId) async {
    final horario = context.read<HorarioService>();
    final citas = context.read<CitaService>();
    final grupos = horario.materiasDeAlumno(alumnoId);
    if (grupos.isEmpty) {
      Snack.error(
        context,
        'No tienes materias disponibles para solicitar citas.',
      );
      return;
    }

    String? grupoId = grupos.first.grupo.id;
    DateTime fecha = DateTime.now().add(const Duration(days: 1));
    final motivoCtrl = TextEditingController();

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: const Text('Nueva cita'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                initialValue: grupoId,
                items: grupos
                    .map(
                      (g) => DropdownMenuItem(
                        value: g.grupo.id,
                        child: Text(
                          '${g.materia.nombre} · ${g.profesor.nombre}',
                        ),
                      ),
                    )
                    .toList(),
                onChanged: (v) => setState(() => grupoId = v),
                decoration: const InputDecoration(
                  labelText: 'Materia / Profesor',
                ),
              ),
              const SizedBox(height: 8),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.calendar_today),
                title: Text(DateFormat('EEE d MMM · HH:mm').format(fecha)),
                onTap: () async {
                  final dia = await showDatePicker(
                    context: ctx,
                    firstDate: DateTime.now(),
                    lastDate: DateTime.now().add(const Duration(days: 90)),
                    initialDate: fecha,
                  );
                  if (dia == null || !ctx.mounted) return;
                  final hora = await showTimePicker(
                    context: ctx,
                    initialTime: TimeOfDay.fromDateTime(fecha),
                  );
                  if (hora == null) return;
                  setState(
                    () => fecha = DateTime(
                      dia.year,
                      dia.month,
                      dia.day,
                      hora.hour,
                      hora.minute,
                    ),
                  );
                },
              ),
              TextField(
                controller: motivoCtrl,
                decoration: const InputDecoration(labelText: 'Motivo'),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Enviar'),
            ),
          ],
        ),
      ),
    );
    final motivo = motivoCtrl.text.trim();
    motivoCtrl.dispose();
    if (ok != true || !context.mounted) return;
    final error = citas.crearCita(
      alumnoId: alumnoId,
      grupoId: grupoId!,
      fechaHora: fecha,
      motivo: motivo.isEmpty ? 'Sin motivo' : motivo,
    );
    if (!context.mounted) return;
    if (error != null) {
      Snack.error(context, error);
    } else {
      Snack.ok(context, 'Solicitud enviada. Espera confirmación del profesor.');
    }
  }
}
