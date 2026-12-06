import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../core/utils/snack.dart';
import '../data/seed_data.dart';
import '../models/equipo.dart';
import '../services/amistad_service.dart';
import '../services/auth_service.dart';
import '../services/cita_service.dart';
import '../services/equipo_service.dart';
import '../widgets/estado_chip.dart';

class EquiposScreen extends StatelessWidget {
  const EquiposScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final alumno = context.watch<AuthService>().actual!;
    final equipos = context.watch<EquipoService>().deAlumno(alumno.id);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Equipos de trabajo'),
        actions: [
          IconButton(
            tooltip: 'Ver mi código de alumno',
            icon: const Icon(Icons.qr_code_2),
            onPressed: () {
              final code = context.read<AmistadService>().generarCodigo(
                alumno.id,
              );
              showDialog<void>(
                context: context,
                builder: (context) => AlertDialog(
                  title: const Text('Tu código de invitación'),
                  content: SelectableText(
                    code,
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Cerrar'),
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _crearEquipo(context, alumno.id),
        icon: const Icon(Icons.group_add_outlined),
        label: const Text('Crear equipo'),
      ),
      body: equipos.isEmpty
          ? const Center(
              child: Text('Aún no perteneces a ningún equipo de trabajo'),
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 88),
              children: equipos
                  .map(
                    (equipo) =>
                        _EquipoCard(equipo: equipo, alumnoId: alumno.id),
                  )
                  .toList(),
            ),
    );
  }

  Future<void> _crearEquipo(BuildContext context, String alumnoId) async {
    final amistadService = context.read<AmistadService>();
    final equipoService = context.read<EquipoService>();
    final amigos = amistadService.amigosDe(alumnoId);
    final nombreCtrl = TextEditingController();
    final codigoCtrl = TextEditingController();
    final integrantes = <String>{alumnoId};
    var errorCodigo = '';
    var materias = equipoService.materiasCompartidas(integrantes);
    String? materiaId = materias.isEmpty ? null : materias.first;

    final valores =
        await showDialog<
          ({String nombre, String materiaId, List<String> integrantes})
        >(
          context: context,
          builder: (dialogContext) => StatefulBuilder(
            builder: (context, setState) {
              void actualizarIntegrantes() {
                materias = equipoService.materiasCompartidas(integrantes);
                if (!materias.contains(materiaId)) {
                  materiaId = materias.isEmpty ? null : materias.first;
                }
              }

              return AlertDialog(
                title: const Text('Crear equipo'),
                content: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      TextField(
                        controller: nombreCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Nombre del equipo',
                        ),
                      ),
                      const SizedBox(height: 12),
                      const Text('Añadir amigos'),
                      if (amigos.isEmpty)
                        const Text('No tienes amigos agregados.')
                      else
                        ...amigos.map((id) {
                          final usuario = SeedData.usuarioPorId(id);
                          return CheckboxListTile(
                            contentPadding: EdgeInsets.zero,
                            value: integrantes.contains(id),
                            title: Text(usuario.nombreMostrar),
                            subtitle: Text(
                              'Código ${amistadService.generarCodigo(id)}',
                            ),
                            onChanged: (seleccionado) {
                              setState(() {
                                if (seleccionado == true) {
                                  integrantes.add(id);
                                } else {
                                  integrantes.remove(id);
                                }
                                actualizarIntegrantes();
                              });
                            },
                          );
                        }),
                      const SizedBox(height: 8),
                      const Text('Añadir alumno por código'),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: codigoCtrl,
                              textCapitalization: TextCapitalization.characters,
                              decoration: const InputDecoration(
                                hintText: 'Código de invitación',
                              ),
                            ),
                          ),
                          IconButton(
                            tooltip: 'Agregar código',
                            icon: const Icon(Icons.person_add_alt_1),
                            onPressed: () {
                              final id = amistadService.alumnoIdPorCodigo(
                                codigoCtrl.text,
                              );
                              if (id == null) {
                                setState(
                                  () => errorCodigo =
                                      'El código no pertenece a un alumno registrado.',
                                );
                                return;
                              }
                              if (id == alumnoId) {
                                setState(
                                  () => errorCodigo =
                                      'Ya estás incluido como líder del equipo.',
                                );
                                return;
                              }
                              setState(() {
                                integrantes.add(id);
                                actualizarIntegrantes();
                                errorCodigo = '';
                                codigoCtrl.clear();
                              });
                            },
                          ),
                        ],
                      ),
                      if (errorCodigo.isNotEmpty)
                        Text(
                          errorCodigo,
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.error,
                          ),
                        ),
                      if (integrantes.length > 1)
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(
                            'Integrantes: ${integrantes.map((id) => SeedData.usuarioPorId(id).nombreMostrar).join(', ')}',
                          ),
                        ),
                      if (integrantes.length > 1)
                        Wrap(
                          spacing: 6,
                          children: integrantes
                              .where((id) => id != alumnoId)
                              .map(
                                (id) => InputChip(
                                  label: Text(
                                    SeedData.usuarioPorId(id).nombreMostrar,
                                  ),
                                  onDeleted: () {
                                    setState(() {
                                      integrantes.remove(id);
                                      actualizarIntegrantes();
                                    });
                                  },
                                ),
                              )
                              .toList(),
                        ),
                      const SizedBox(height: 12),
                      if (materias.isEmpty)
                        const Text(
                          'Los integrantes necesitan compartir al menos un grupo para poder agendar con su profesor.',
                        )
                      else if (integrantes.length < 2)
                        const Text('Agrega al menos un integrante más.')
                      else
                        DropdownButtonFormField<String>(
                          initialValue: materiaId,
                          decoration: const InputDecoration(
                            labelText: 'Materia común',
                          ),
                          items: materias
                              .map(
                                (id) => DropdownMenuItem(
                                  value: id,
                                  child: Text(SeedData.materiaPorId(id).nombre),
                                ),
                              )
                              .toList(),
                          onChanged: (id) => setState(() => materiaId = id),
                        ),
                    ],
                  ),
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(dialogContext),
                    child: const Text('Cancelar'),
                  ),
                  FilledButton(
                    onPressed: materiaId == null || integrantes.length < 2
                        ? null
                        : () => Navigator.pop(dialogContext, (
                            nombre: nombreCtrl.text.trim(),
                            materiaId: materiaId!,
                            integrantes: integrantes.toList(),
                          )),
                    child: const Text('Crear equipo'),
                  ),
                ],
              );
            },
          ),
        );
    nombreCtrl.dispose();
    codigoCtrl.dispose();
    if (valores == null || !context.mounted) return;

    final error = equipoService.crear(
      nombre: valores.nombre,
      materiaId: valores.materiaId,
      liderId: alumnoId,
      integrantesIds: valores.integrantes,
    );
    if (error != null) {
      Snack.error(context, error);
    } else {
      Snack.ok(context, 'Equipo creado.');
    }
  }
}

class _EquipoCard extends StatelessWidget {
  final Equipo equipo;
  final String alumnoId;

  const _EquipoCard({required this.equipo, required this.alumnoId});

  @override
  Widget build(BuildContext context) {
    final equipoService = context.read<EquipoService>();
    final citas = context
        .watch<CitaService>()
        .citasDeAlumno(alumnoId)
        .where((cita) => cita.equipoId == equipo.id)
        .toList();
    final materia = SeedData.materiaPorId(equipo.materiaId);
    final lider = SeedData.usuarioPorId(equipo.liderId);

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: ExpansionTile(
        leading: const CircleAvatar(child: Icon(Icons.groups_outlined)),
        title: Text(equipo.nombre),
        subtitle: Text(
          '${materia.nombre} · Líder: ${lider.nombreMostrar} · ${equipo.integrantesIds.length} integrantes',
        ),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: Text(
              equipo.integrantesIds
                  .map((id) => SeedData.usuarioPorId(id).nombreMostrar)
                  .join(' · '),
            ),
          ),
          if (equipo.liderId == alumnoId)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                icon: const Icon(Icons.event_available),
                label: const Text('Agendar cita de equipo'),
                onPressed: () => _agendar(context, equipo, equipoService),
              ),
            ),
          if (citas.isEmpty)
            const ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text('El equipo aún no tiene citas.'),
            )
          else
            ...citas.map((cita) {
              final profesor = SeedData.usuarioPorId(cita.profesorId);
              return ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  DateFormat('EEE d MMM · HH:mm').format(cita.fechaHora),
                ),
                subtitle: Text(
                  '${profesor.nombreMostrar} · ${cita.motivo}'
                  '${cita.respuestaProfesor == null ? '' : '\n${cita.respuestaProfesor}'}',
                ),
                trailing: EstadoChip(estado: cita.estado),
              );
            }),
        ],
      ),
    );
  }

  Future<void> _agendar(
    BuildContext context,
    Equipo equipo,
    EquipoService equipoService,
  ) async {
    final grupos = equipoService.gruposCompartidos(
      equipo.integrantesIds,
      equipo.materiaId,
    );
    if (grupos.isEmpty) {
      Snack.error(
        context,
        'No hay grupos comunes para agendar con un profesor.',
      );
      return;
    }

    String? grupoId = grupos.first.id;
    DateTime fecha = DateTime.now().add(const Duration(days: 1));
    final motivoCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: Text('Cita de ${equipo.nombre}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                initialValue: grupoId,
                decoration: const InputDecoration(
                  labelText: 'Grupo / profesor',
                ),
                items: grupos.map((grupo) {
                  final profe = SeedData.usuarioPorId(grupo.profesorId);
                  return DropdownMenuItem(
                    value: grupo.id,
                    child: Text('${profe.nombreMostrar} · ${grupo.id}'),
                  );
                }).toList(),
                onChanged: (id) => setState(() => grupoId = id),
              ),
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
                decoration: const InputDecoration(labelText: 'Tema de la cita'),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Enviar solicitud'),
            ),
          ],
        ),
      ),
    );
    final motivo = motivoCtrl.text.trim();
    motivoCtrl.dispose();
    if (ok != true || !context.mounted) return;

    final error = context.read<CitaService>().crearCitaEquipo(
      equipoId: equipo.id,
      liderId: alumnoId,
      grupoId: grupoId!,
      fechaHora: fecha,
      motivo: motivo.isEmpty
          ? 'Trabajo de ${SeedData.materiaPorId(equipo.materiaId).nombre}'
          : motivo,
    );
    if (!context.mounted) return;
    if (error != null) {
      Snack.error(context, error);
    } else {
      Snack.ok(context, 'Solicitud enviada al profesor del grupo.');
    }
  }
}
