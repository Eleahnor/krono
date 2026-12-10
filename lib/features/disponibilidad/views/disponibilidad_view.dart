import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/horario_academico.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/fechas.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/vistas_estado.dart';
import '../../../domain/models/academico.dart';
import '../../../domain/models/usuario.dart';
import '../../auth/viewmodels/sesion_viewmodel.dart';
import '../viewmodels/disponibilidad_viewmodel.dart';

/// Disponibilidad del profesor: estado, anticipación mínima y CRUD de
/// franjas (RF-04, RF-16, RN-08, RF-27).
class DisponibilidadView extends ConsumerWidget {
  const DisponibilidadView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final yo = ref.watch(usuarioActualProvider);
    final franjas = ref.watch(misFranjasProvider);
    final vm = ref.read(disponibilidadViewModelProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Disponibilidad')),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: null, // varias pestañas del shell tienen FAB a la vez
        onPressed: () => _editar(context, ref),
        icon: const Icon(Icons.add),
        label: const Text('Nueva franja'),
      ),
      body: ListView(padding: const EdgeInsets.only(bottom: 96), children: [
        const TituloSeccion('Estado actual'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Wrap(spacing: 8, runSpacing: 4, children: [
            for (final e in EstadoProfesor.values)
              ChoiceChip(
                label: Text(e.etiqueta),
                selected: yo.estadoProfesor == e,
                onSelected: (_) => Avisos.ejecutar(
                  context,
                  () => ref.read(sesionProvider.notifier).actualizarPerfil(yo.copyWith(estadoProfesor: e)),
                  exito: 'Estado: ${e.etiqueta}',
                ),
              ),
          ]),
        ),
        const TituloSeccion('Anticipación mínima'),
        ListTile(
          leading: const Icon(Icons.timer_outlined),
          title: Text('${yo.anticipacionHoras} horas'),
          subtitle: const Text('Para solicitar, cancelar o reagendar (RN-08)'),
          trailing: const Icon(Icons.edit),
          onTap: () async {
            final horas = await showDialog<int>(
              context: context,
              builder: (ctx) => SimpleDialog(
                title: const Text('Anticipación mínima'),
                children: [
                  for (final h in const [0, 2, 6, 12, 24, 48, 72])
                    SimpleDialogOption(
                      onPressed: () => Navigator.pop(ctx, h),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Text(h == 0 ? 'Sin anticipación' : '$h horas'),
                      ),
                    ),
                ],
              ),
            );
            if (horas == null || !context.mounted) return;
            await Avisos.ejecutar(context, () => vm.actualizarAnticipacion(horas), exito: 'Anticipación actualizada');
          },
        ),
        const TituloSeccion('Franjas semanales'),
        AsyncVista(
          valor: franjas,
          datos: (lista) => lista.isEmpty
              ? const Padding(
                  padding: EdgeInsets.all(16),
                  child: Text('Agrega franjas para que los alumnos puedan pedirte cita.'),
                )
              : Column(children: [
                  for (final f in lista)
                    Card(
                      child: ListTile(
                        leading: CircleAvatar(child: Text(HorarioAcademico.diasCortos[f.diaSemana - 1])),
                        title: Text('${f.horaInicio} – ${f.horaFin}'),
                        subtitle: Text('${HorarioAcademico.nombreDia(f.diaSemana)}'
                            '${f.lugar == null ? '' : ' · ${f.lugar}'} · '
                            '${(Fechas.minutos(f.horaFin) - Fechas.minutos(f.horaInicio)) ~/ HorarioAcademico.duracionCitaMinutos} citas de 30 min'),
                        onTap: () => _editar(context, ref, franja: f),
                        trailing: IconButton(
                          tooltip: 'Eliminar franja',
                          icon: Icon(Icons.delete_outline, color: context.colors.error),
                          onPressed: () async {
                            final ok = await Avisos.confirmar(
                              context,
                              titulo: '¿Eliminar franja?',
                              mensaje: 'Las citas ya agendadas no se cancelan.',
                              confirmar: 'Eliminar',
                            );
                            if (ok && context.mounted) {
                              await Avisos.ejecutar(context, () => vm.eliminar(f), exito: 'Franja eliminada');
                            }
                          },
                        ),
                      ),
                    ),
                ]),
        ),
      ]),
    );
  }

  Future<void> _editar(BuildContext context, WidgetRef ref, {Franja? franja}) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _FranjaSheet(franja: franja),
    );
  }
}

class _FranjaSheet extends ConsumerStatefulWidget {
  final Franja? franja;
  const _FranjaSheet({this.franja});

  @override
  ConsumerState<_FranjaSheet> createState() => _FranjaSheetState();
}

class _FranjaSheetState extends ConsumerState<_FranjaSheet> {
  late int _dia = widget.franja?.diaSemana ?? 1;
  late TimeOfDay _inicio = _t(widget.franja?.horaInicio ?? '12:00');
  late TimeOfDay _fin = _t(widget.franja?.horaFin ?? '14:00');
  late final _lugar = TextEditingController(text: widget.franja?.lugar ?? '');

  static TimeOfDay _t(String hhmm) {
    final m = Fechas.minutos(hhmm);
    return TimeOfDay(hour: m ~/ 60, minute: m % 60);
  }

  static String _s(TimeOfDay t) => Fechas.hhmm(t.hour * 60 + t.minute);

  @override
  void dispose() {
    _lugar.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(widget.franja == null ? 'Nueva franja' : 'Editar franja', style: context.textos.titleLarge),
              const SizedBox(height: 12),
              Wrap(spacing: 6, children: [
                for (var d = 1; d <= 6; d++)
                  ChoiceChip(
                    label: Text(HorarioAcademico.diasCortos[d - 1]),
                    selected: _dia == d,
                    onSelected: (_) => setState(() => _dia = d),
                  ),
              ]),
              const SizedBox(height: 12),
              Row(children: [
                Expanded(
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.schedule),
                    label: Text('Inicio ${_s(_inicio)}'),
                    onPressed: () async {
                      final t = await showTimePicker(context: context, initialTime: _inicio);
                      if (t != null) setState(() => _inicio = t);
                    },
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.schedule),
                    label: Text('Fin ${_s(_fin)}'),
                    onPressed: () async {
                      final t = await showTimePicker(context: context, initialTime: _fin);
                      if (t != null) setState(() => _fin = t);
                    },
                  ),
                ),
              ]),
              const SizedBox(height: 12),
              TextField(
                controller: _lugar,
                decoration: const InputDecoration(
                  labelText: 'Lugar (opcional)',
                  helperText: 'Si lo dejas vacío se usa tu cubículo',
                ),
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () async {
                  final ok = await Avisos.ejecutar(
                    context,
                    () => ref.read(disponibilidadViewModelProvider).guardar(
                          id: widget.franja?.id,
                          dia: _dia,
                          inicio: _s(_inicio),
                          fin: _s(_fin),
                          lugar: _lugar.text,
                        ),
                    exito: 'Franja guardada',
                  );
                  if (ok && context.mounted) Navigator.pop(context);
                },
                child: const Text('Guardar'),
              ),
              const SizedBox(height: 16),
            ]),
          ),
        ),
      );
}
