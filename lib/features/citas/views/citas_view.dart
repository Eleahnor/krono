import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/fechas.dart';
import '../../../core/widgets/comunes.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/vistas_estado.dart';
import '../../../data/providers.dart';
import '../../../domain/models/catalogo.dart';
import '../../../domain/models/cita.dart';
import '../../../domain/models/usuario.dart';
import '../../auth/viewmodels/sesion_viewmodel.dart';
import '../viewmodels/citas_viewmodel.dart';
import '../widgets/cita_widgets.dart';
import 'cita_detalle_view.dart';
import 'solicitar_cita_view.dart';

/// Lista de citas con búsqueda, filtros, orden y acceso al detalle (RF-28).
class CitasView extends ConsumerStatefulWidget {
  const CitasView({super.key});

  @override
  ConsumerState<CitasView> createState() => _CitasViewState();
}

class _CitasViewState extends ConsumerState<CitasView> {
  final _buscar = TextEditingController();

  @override
  void dispose() {
    _buscar.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final yo = ref.watch(usuarioActualProvider);
    final citas = ref.watch(citasProvider);
    final cat = ref.watch(catalogoProvider);
    final filtros = ref.watch(filtrosCitasProvider);
    final notifier = ref.read(filtrosCitasProvider.notifier);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Citas'),
        actions: [
          PopupMenuButton<OrdenCitas>(
            tooltip: 'Ordenar',
            icon: const Icon(Icons.sort),
            initialValue: filtros.orden,
            onSelected: (o) => notifier.actualizar((f) => f.copyWith(orden: o)),
            itemBuilder: (_) => [
              for (final o in OrdenCitas.values) PopupMenuItem(value: o, child: Text(o.etiqueta)),
            ],
          ),
          const CampanaNotificaciones(),
        ],
      ),
      floatingActionButton: yo.atiendeCitas
          ? FloatingActionButton.extended(
              heroTag: null, // varias pestañas del shell tienen FAB a la vez
              onPressed: () => _convocar(context, yo),
              icon: const Icon(Icons.groups),
              label: const Text('Convocar grupo'),
            )
          : yo.esAlumno
              ? FloatingActionButton.extended(
                  heroTag: null, // varias pestañas del shell tienen FAB a la vez
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const SolicitarCitaView()),
                  ),
                  icon: const Icon(Icons.add),
                  label: const Text('Solicitar cita'),
                )
              : null,
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
          child: SearchBar(
            controller: _buscar,
            hintText: 'Buscar por nombre, materia, motivo…',
            leading: const Icon(Icons.search),
            trailing: [
              if (filtros.texto.isNotEmpty)
                IconButton(
                  tooltip: 'Borrar búsqueda',
                  icon: const Icon(Icons.clear),
                  onPressed: () {
                    _buscar.clear();
                    notifier.actualizar((f) => f.copyWith(texto: ''));
                  },
                ),
            ],
            onChanged: (t) => notifier.actualizar((f) => f.copyWith(texto: t)),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: SegmentedButton<FiltroFecha>(
            segments: const [
              ButtonSegment(value: FiltroFecha.proximas, label: Text('Próximas'), icon: Icon(Icons.upcoming)),
              ButtonSegment(value: FiltroFecha.pasadas, label: Text('Pasadas'), icon: Icon(Icons.history)),
              ButtonSegment(value: FiltroFecha.todas, label: Text('Todas')),
            ],
            selected: {filtros.fecha},
            onSelectionChanged: (s) => notifier.actualizar((f) => f.copyWith(fecha: s.first)),
          ),
        ),
        SizedBox(
          height: 52,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            children: [
              for (final e in EstadoCita.values)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: FilterChip(
                    avatar: Icon(estiloEstado(context, e).$2, size: 18),
                    label: Text(e.etiqueta),
                    selected: filtros.estados.contains(e),
                    onSelected: (sel) => notifier.actualizar((f) => f.copyWith(
                          estados: sel ? {...f.estados, e} : ({...f.estados}..remove(e)),
                        )),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: PopupMenuButton<PropositoCita?>(
                  tooltip: 'Filtrar por propósito',
                  onSelected: (p) => notifier.actualizar((f) => f.copyWith(proposito: p)),
                  itemBuilder: (_) => [
                    const PopupMenuItem(value: null, child: Text('Todos los propósitos')),
                    for (final p in PropositoCita.values) PopupMenuItem(value: p, child: Text(p.etiqueta)),
                  ],
                  child: Chip(
                    avatar: const Icon(Icons.filter_list, size: 18),
                    label: Text(filtros.proposito?.etiqueta ?? 'Propósito'),
                  ),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: AsyncVista(
            valor: citas,
            reintentar: () => ref.invalidate(citasProvider),
            datos: (lista) => AsyncVista(
              valor: cat,
              datos: (catalogo) {
                final visibles = filtros.aplicar(lista, catalogo, DateTime.now());
                if (visibles.isEmpty) {
                  return VistaVacia(
                    icono: Icons.event_available_outlined,
                    titulo: lista.isEmpty ? 'Aún no tienes citas' : 'Ninguna cita coincide',
                    mensaje: lista.isEmpty
                        ? (yo.esAlumno ? 'Solicita una asesoría con tus profesores.' : 'Las solicitudes aparecerán aquí.')
                        : 'Prueba con otros filtros.',
                    accion: filtros.activos
                        ? TextButton(onPressed: notifier.limpiar, child: const Text('Limpiar filtros'))
                        : null,
                  );
                }
                return RefreshIndicator(
                  onRefresh: () async {
                    await ref.read(syncServiceProvider)?.sincronizar();
                    ref.invalidate(citasProvider);
                  },
                  child: ListView.builder(
                    padding: const EdgeInsets.only(top: 4, bottom: 96),
                    itemCount: visibles.length + 1,
                    itemBuilder: (context, i) {
                      if (i == 0) {
                        return Padding(
                          padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
                          child: Text('${visibles.length} cita(s)', style: context.textos.labelMedium),
                        );
                      }
                      final c = visibles[i - 1];
                      return CitaTile(
                        cita: c,
                        catalogo: catalogo,
                        usuarioId: yo.id,
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => CitaDetalleView(citaId: c.id)),
                        ),
                      );
                    },
                  ),
                );
              },
            ),
          ),
        ),
      ]),
    );
  }

  Future<void> _convocar(BuildContext context, Usuario yo) async {
    final cat = await ref.read(catalogoProvider.future);
    if (!context.mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _ConvocarSheet(cat: cat, yo: yo),
    );
  }
}

/// El profesor (tutor grupal o docente) convoca a todo un grupo (RF-19).
class _ConvocarSheet extends ConsumerStatefulWidget {
  final Catalogo cat;
  final Usuario yo;
  const _ConvocarSheet({required this.cat, required this.yo});

  @override
  ConsumerState<_ConvocarSheet> createState() => _ConvocarSheetState();
}

class _ConvocarSheetState extends ConsumerState<_ConvocarSheet> {
  final _motivo = TextEditingController();
  String? _grupoId;
  DateTime? _fecha;
  PropositoCita _proposito = PropositoCita.asesoriaGrupal;

  @override
  void dispose() {
    _motivo.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final grupos = widget.cat.gruposDeProfesor(widget.yo.id);
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        child: grupos.isEmpty
            ? const Padding(
                padding: EdgeInsets.all(24),
                child: Text('No tienes grupos registrados. Agrégalos desde tu horario.'),
              )
            : Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Text('Convocar a un grupo', style: context.textos.titleLarge),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: _grupoId,
                    decoration: const InputDecoration(labelText: 'Grupo'),
                    items: [
                      for (final g in grupos)
                        DropdownMenuItem(
                          value: g.id,
                          child: Text('${g.clave} · ${widget.cat.materia(g.materiaId)?.nombre ?? ''} '
                              '(${widget.cat.integrantesDeGrupo(g.id).length})'),
                        ),
                    ],
                    onChanged: (v) => setState(() => _grupoId = v),
                  ),
                  const SizedBox(height: 12),
                  SegmentedButton<PropositoCita>(
                    segments: const [
                      ButtonSegment(value: PropositoCita.asesoriaGrupal, label: Text('Asesoría')),
                      ButtonSegment(value: PropositoCita.tutoria, label: Text('Tutoría grupal')),
                    ],
                    selected: {_proposito},
                    onSelectionChanged: (s) => setState(() => _proposito = s.first),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    icon: const Icon(Icons.event),
                    label: Text(_fecha == null ? 'Elegir fecha y hora' : Fechas.larga(_fecha!)),
                    onPressed: () async {
                      final f = await Avisos.elegirFechaHora(context);
                      if (f != null) setState(() => _fecha = f);
                    },
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _motivo,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(labelText: 'Tema de la sesión'),
                  ),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    icon: const Icon(Icons.send),
                    label: const Text('Convocar'),
                    onPressed: _grupoId == null || _fecha == null
                        ? null
                        : () async {
                            final ok = await Avisos.ejecutar(
                              context,
                              () => ref.read(citasProvider.notifier).convocarGrupo(
                                    grupoId: _grupoId!,
                                    fecha: _fecha!,
                                    motivo: _motivo.text,
                                    proposito: _proposito,
                                  ),
                              exito: 'Convocatoria enviada al grupo',
                            );
                            if (ok && context.mounted) Navigator.pop(context);
                          },
                  ),
                  const SizedBox(height: 16),
                ]),
              ),
      ),
    );
  }
}
