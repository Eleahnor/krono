import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../core/constants/colors.dart';
import '../core/utils/campus.dart';
import '../core/utils/snack.dart';
import '../data/seed_data.dart';
import '../models/cita.dart';
import '../models/usuario.dart';
import '../services/auth_service.dart';
import '../services/cita_service.dart';
import '../services/equipo_service.dart';
import '../services/horario_service.dart';
import '../widgets/estado_chip.dart';
import '../widgets/notification_bell.dart';
import '../widgets/reagendacion_dialog.dart';

class ProfesorCitasScreen extends StatelessWidget {
  const ProfesorCitasScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final profe = context.watch<AuthService>().actual!;
    final citas = context.watch<CitaService>().citasDeProfesor(profe.id);
    final individuales = citas.where((cita) => cita.equipoId == null).toList();
    final deEquipos = citas.where((cita) => cita.equipoId != null).toList();
    final horario = context.read<HorarioService>();

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Gestión de citas'),
          actions: [NotificationBell(usuarioId: profe.id)],
          bottom: TabBar(
            tabs: [
              Tab(text: 'Individuales (${individuales.length})'),
              Tab(text: 'Por equipos (${deEquipos.length})'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            _ListaCitasProfesor(
              citas: individuales,
              profesorId: profe.id,
              horario: horario,
            ),
            _CitasDeEquiposPorGrupo(
              citas: deEquipos,
              profesorId: profe.id,
              horario: horario,
            ),
          ],
        ),
      ),
    );
  }
}

class _ListaCitasProfesor extends StatelessWidget {
  final List<Cita> citas;
  final String profesorId;
  final HorarioService horario;

  const _ListaCitasProfesor({
    required this.citas,
    required this.profesorId,
    required this.horario,
  });

  @override
  Widget build(BuildContext context) {
    if (citas.isEmpty) {
      return const Center(child: Text('Sin citas individuales'));
    }
    return ListView(
      padding: const EdgeInsets.all(12),
      children: citas
          .map(
            (cita) => _CitaProfesorCard(
              cita: cita,
              profesorId: profesorId,
              horario: horario,
            ),
          )
          .toList(),
    );
  }
}

class _CitasDeEquiposPorGrupo extends StatelessWidget {
  final List<Cita> citas;
  final String profesorId;
  final HorarioService horario;

  const _CitasDeEquiposPorGrupo({
    required this.citas,
    required this.profesorId,
    required this.horario,
  });

  @override
  Widget build(BuildContext context) {
    if (citas.isEmpty) return const Center(child: Text('Sin citas de equipos'));
    final grupos = citas.map((cita) => cita.grupoId).toSet().toList()..sort();

    return ListView(
      padding: const EdgeInsets.all(12),
      children: grupos.map((grupoId) {
        final citasGrupo =
            citas.where((cita) => cita.grupoId == grupoId).toList()
              ..sort((a, b) => a.fechaHora.compareTo(b.fechaHora));
        final materia = horario.materiaDeGrupo(grupoId);
        return Card(
          margin: const EdgeInsets.only(bottom: 12),
          child: ExpansionTile(
            initiallyExpanded: true,
            leading: const Icon(Icons.groups_outlined),
            title: Text('${materia.nombre} · Grupo $grupoId'),
            subtitle: Text('${citasGrupo.length} cita(s) de equipos'),
            childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            children: citasGrupo
                .map(
                  (cita) => _CitaProfesorCard(
                    cita: cita,
                    profesorId: profesorId,
                    horario: horario,
                  ),
                )
                .toList(),
          ),
        );
      }).toList(),
    );
  }
}

class _CitaProfesorCard extends StatelessWidget {
  final Cita cita;
  final String profesorId;
  final HorarioService horario;

  const _CitaProfesorCard({
    required this.cita,
    required this.profesorId,
    required this.horario,
  });

  @override
  Widget build(BuildContext context) {
    final equipo = cita.equipoId == null
        ? null
        : context.watch<EquipoService>().porId(cita.equipoId!);
    final alumno = SeedData.usuarioPorId(cita.alumnoId);
    final materia = horario.materiaDeGrupo(cita.grupoId);
    final grupo = horario.grupoDe(cita.grupoId);
    final servicio = context.read<CitaService>();

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    equipo == null
                        ? '${alumno.nombreMostrar} · ${alumno.boleta}'
                        : equipo.nombre,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
                EstadoChip(estado: cita.estado),
              ],
            ),
            const SizedBox(height: 6),
            if (equipo != null)
              Text(
                'Integrantes: ${cita.participantes.map((id) => SeedData.usuarioPorId(id).nombreMostrar).join(', ')}',
              ),
            Text(
              '${materia.nombre} · ${materia.clave} · Grupo ${cita.grupoId}',
            ),
            Text(
              '${grupo.carrera.codigo} · ${grupo.semestre}º semestre · '
              '${descripcionSalon(grupo.salon)}',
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
            if (cita.estado == EstadoCita.pendiente)
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: KronoColors.info,
                      foregroundColor: Colors.black87,
                    ),
                    icon: const Icon(Icons.check),
                    label: const Text('Aceptar'),
                    onPressed: () => _responder(
                      context,
                      servicio.responder(
                        citaId: cita.id,
                        profesorId: profesorId,
                        nuevoEstado: EstadoCita.aceptada,
                      ),
                      'Cita aceptada. Alumno notificado.',
                    ),
                  ),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: KronoColors.error,
                    ),
                    icon: const Icon(Icons.close),
                    label: const Text('Rechazar'),
                    onPressed: () => _responder(
                      context,
                      servicio.responder(
                        citaId: cita.id,
                        profesorId: profesorId,
                        nuevoEstado: EstadoCita.rechazada,
                      ),
                      'Solicitud rechazada. Alumno notificado.',
                    ),
                  ),
                  TextButton.icon(
                    icon: const Icon(Icons.event_repeat),
                    label: const Text('Proponer otro horario'),
                    onPressed: () =>
                        _proponerHorario(context, cita, profesorId),
                  ),
                ],
              )
            else if (cita.estado == EstadoCita.reagendacionPendienteAlumno)
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  FilledButton.icon(
                    icon: const Icon(Icons.check),
                    label: const Text('Aceptar horario'),
                    onPressed: () => _responder(
                      context,
                      servicio.aceptarReagendacion(
                        citaId: cita.id,
                        respondedorId: profesorId,
                      ),
                      'Horario aceptado. Alumno notificado.',
                    ),
                  ),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: KronoColors.error,
                    ),
                    icon: const Icon(Icons.close),
                    label: const Text('Rechazar'),
                    onPressed: () => _responder(
                      context,
                      servicio.rechazarReagendacion(
                        citaId: cita.id,
                        respondedorId: profesorId,
                      ),
                      'Propuesta rechazada. Alumno notificado.',
                    ),
                  ),
                  TextButton.icon(
                    icon: const Icon(Icons.edit_calendar_outlined),
                    label: const Text('Proponer otra fecha'),
                    onPressed: () =>
                        _proponerHorario(context, cita, profesorId),
                  ),
                ],
              )
            else if (cita.estado == EstadoCita.aceptada ||
                cita.estado == EstadoCita.reagendacionPendienteProfesor)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  icon: const Icon(Icons.event_repeat),
                  label: Text(
                    cita.estado == EstadoCita.reagendacionPendienteProfesor
                        ? 'Modificar propuesta'
                        : 'Reagendar cita',
                  ),
                  onPressed: () => _proponerHorario(context, cita, profesorId),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _proponerHorario(
    BuildContext context,
    Cita cita,
    String profesorId,
  ) async {
    final propuesta = await mostrarDialogoReagendacion(
      context,
      fechaInicial: cita.fechaHoraPropuesta ?? cita.fechaHora,
      titulo: 'Proponer nuevo horario',
    );
    if (propuesta == null || !context.mounted) return;
    final error = context.read<CitaService>().proponerReagendacion(
      citaId: cita.id,
      solicitanteId: profesorId,
      fechaHora: propuesta.fechaHora,
      mensaje: propuesta.mensaje,
    );
    if (error != null) {
      Snack.error(context, error);
    } else {
      Snack.ok(context, 'Propuesta enviada al alumno.');
    }
  }

  void _responder(BuildContext context, String? error, String mensaje) {
    if (error != null) {
      Snack.error(context, error);
    } else {
      Snack.ok(context, mensaje);
    }
  }
}
