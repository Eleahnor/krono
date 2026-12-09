import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/horario_academico.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/campus.dart';
import '../../../core/utils/fechas.dart';
import '../../../core/widgets/vistas_estado.dart';
import '../../../data/providers.dart';
import '../../../domain/models/catalogo.dart';

enum VistaHorario { lista, dias, cuadricula }

extension VistaHorarioX on VistaHorario {
  String get etiqueta => switch (this) {
        VistaHorario.lista => 'Lista',
        VistaHorario.dias => 'Por día',
        VistaHorario.cuadricula => 'Cuadrícula semanal',
      };

  IconData get icono => switch (this) {
        VistaHorario.lista => Icons.view_agenda_outlined,
        VistaHorario.dias => Icons.view_day_outlined,
        VistaHorario.cuadricula => Icons.calendar_view_week_outlined,
      };
}

/// Vista preferida del horario, persistente (SharedPreferences, sesión F24).
final vistaHorarioProvider = NotifierProvider<VistaHorarioNotifier, VistaHorario>(VistaHorarioNotifier.new);

class VistaHorarioNotifier extends Notifier<VistaHorario> {
  static const _clave = 'escomeet_vista_horario';

  @override
  VistaHorario build() {
    final guardada = ref.read(sharedPrefsProvider).getString(_clave);
    return VistaHorario.values.where((v) => v.name == guardada).firstOrNull ?? VistaHorario.lista;
  }

  Future<void> cambiar(VistaHorario v) async {
    state = v;
    await ref.read(sharedPrefsProvider).setString(_clave, v.name);
  }
}

/// Botón para cambiar entre vistas del horario.
class SelectorVistaHorario extends ConsumerWidget {
  const SelectorVistaHorario({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final actual = ref.watch(vistaHorarioProvider);
    return PopupMenuButton<VistaHorario>(
      tooltip: 'Cambiar vista',
      icon: Icon(actual.icono),
      initialValue: actual,
      onSelected: ref.read(vistaHorarioProvider.notifier).cambiar,
      itemBuilder: (_) => [
        for (final v in VistaHorario.values)
          PopupMenuItem(value: v, child: ListTile(leading: Icon(v.icono), title: Text(v.etiqueta))),
      ],
    );
  }
}

/// Horario semanal con tres modos de visualización.
class HorarioSemanal extends ConsumerWidget {
  final List<ClaseVista> clases;
  final void Function(ClaseVista clase)? onTap;

  /// Muestra el profesor (vista de alumno) o el grupo (vista de profesor).
  final bool mostrarProfesor;
  final Widget? vacio;

  const HorarioSemanal({
    super.key,
    required this.clases,
    this.onTap,
    this.mostrarProfesor = true,
    this.vacio,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (clases.isEmpty) {
      return vacio ??
          const VistaVacia(
            icono: Icons.event_note_outlined,
            titulo: 'Sin clases registradas',
            mensaje: 'Agrega tus materias para ver tu horario.',
          );
    }
    return switch (ref.watch(vistaHorarioProvider)) {
      VistaHorario.lista => _VistaLista(clases, onTap, mostrarProfesor),
      VistaHorario.dias => _VistaDias(clases, onTap, mostrarProfesor),
      VistaHorario.cuadricula => _VistaCuadricula(clases, onTap),
    };
  }
}

/// Tarjeta de una clase.
class ClaseTile extends StatelessWidget {
  final ClaseVista vista;
  final VoidCallback? onTap;
  final bool mostrarProfesor;
  final bool resaltarActiva;

  const ClaseTile({
    super.key,
    required this.vista,
    this.onTap,
    this.mostrarProfesor = true,
    this.resaltarActiva = false,
  });

  bool _enCurso() {
    final ahora = DateTime.now();
    final m = ahora.hour * 60 + ahora.minute;
    return ahora.weekday == vista.clase.diaSemana &&
        m >= Fechas.minutos(vista.clase.horaInicio) &&
        m < Fechas.minutos(vista.clase.horaFin);
  }

  @override
  Widget build(BuildContext context) {
    final c = vista.clase;
    final color = context.palette.colorDeMateria(vista.materia.nombre);
    final activa = resaltarActiva && _enCurso();
    final detalle = mostrarProfesor
        ? (vista.profesor?.nombreMostrar ?? 'Profesor sin asignar')
        : 'Grupo ${vista.grupo.clave}';
    return Card(
      clipBehavior: Clip.antiAlias,
      shape: activa
          ? RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(color: context.colors.primary, width: 2),
            )
          : null,
      child: InkWell(
        onTap: onTap,
        child: IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Container(width: 8, color: color),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Expanded(child: Text(vista.materia.nombre, style: context.textos.titleSmall)),
                    if (activa)
                      const Chip(
                        visualDensity: VisualDensity.compact,
                        avatar: Icon(Icons.play_circle, size: 16),
                        label: Text('En curso'),
                      ),
                  ]),
                  const SizedBox(height: 4),
                  Text('${c.horaInicio} – ${c.horaFin} · $detalle', style: context.textos.bodyMedium),
                  const SizedBox(height: 2),
                  Row(children: [
                    Icon(c.esLaboratorio ? Icons.science_outlined : Icons.meeting_room_outlined, size: 16),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        etiquetaSalon(c.salon, esLaboratorio: c.esLaboratorio),
                        style: context.textos.bodySmall,
                      ),
                    ),
                  ]),
                ]),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

Map<int, List<ClaseVista>> _porDia(List<ClaseVista> clases) {
  final mapa = <int, List<ClaseVista>>{};
  for (final c in clases) {
    mapa.putIfAbsent(c.clase.diaSemana, () => []).add(c);
  }
  for (final l in mapa.values) {
    l.sort((a, b) => a.clase.horaInicio.compareTo(b.clase.horaInicio));
  }
  return mapa;
}

class _VistaLista extends StatelessWidget {
  final List<ClaseVista> clases;
  final void Function(ClaseVista)? onTap;
  final bool mostrarProfesor;

  const _VistaLista(this.clases, this.onTap, this.mostrarProfesor);

  @override
  Widget build(BuildContext context) {
    final porDia = _porDia(clases);
    final dias = porDia.keys.toList()..sort();
    return ListView(
      padding: const EdgeInsets.only(bottom: 88),
      children: [
        for (final d in dias) ...[
          TituloSeccion(HorarioAcademico.nombreDia(d)),
          for (final c in porDia[d]!)
            ClaseTile(
              vista: c,
              mostrarProfesor: mostrarProfesor,
              resaltarActiva: true,
              onTap: onTap == null ? null : () => onTap!(c),
            ),
        ],
      ],
    );
  }
}

class _VistaDias extends StatelessWidget {
  final List<ClaseVista> clases;
  final void Function(ClaseVista)? onTap;
  final bool mostrarProfesor;

  const _VistaDias(this.clases, this.onTap, this.mostrarProfesor);

  @override
  Widget build(BuildContext context) {
    final porDia = _porDia(clases);
    final hoy = DateTime.now().weekday;
    return DefaultTabController(
      length: 6,
      initialIndex: hoy > 6 ? 0 : hoy - 1,
      child: Column(children: [
        TabBar(
          isScrollable: true,
          tabAlignment: TabAlignment.start,
          tabs: [for (var d = 1; d <= 6; d++) Tab(text: HorarioAcademico.diasCortos[d - 1])],
        ),
        Expanded(
          child: TabBarView(children: [
            for (var d = 1; d <= 6; d++)
              (porDia[d] ?? []).isEmpty
                  ? const VistaVacia(icono: Icons.weekend_outlined, titulo: 'Sin clases este día')
                  : ListView(
                      padding: const EdgeInsets.only(top: 8, bottom: 88),
                      children: [
                        for (final c in porDia[d]!)
                          ClaseTile(
                            vista: c,
                            mostrarProfesor: mostrarProfesor,
                            resaltarActiva: true,
                            onTap: onTap == null ? null : () => onTap!(c),
                          ),
                      ],
                    ),
          ]),
        ),
      ]),
    );
  }
}

class _VistaCuadricula extends StatelessWidget {
  final List<ClaseVista> clases;
  final void Function(ClaseVista)? onTap;

  const _VistaCuadricula(this.clases, this.onTap);

  static const _altoMedia = 34.0;
  static const _anchoDia = 112.0;
  static const _anchoHoras = 52.0;

  @override
  Widget build(BuildContext context) {
    const inicio = HorarioAcademico.inicioJornada;
    const fin = HorarioAcademico.finJornada;
    final dias = clases.any((c) => c.clase.diaSemana == 6) ? 6 : 5;
    // Texto escalable (RNF-05): la cuadrícula crece con el tamaño de fuente.
    final media = _altoMedia * MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 1.6).toDouble();
    final alto = (fin - inicio) / 30 * media;
    return SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: 88),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const SizedBox(width: _anchoHoras),
            for (var d = 1; d <= dias; d++)
              SizedBox(
                width: _anchoDia,
                height: 36,
                child: Center(child: Text(HorarioAcademico.diasCortos[d - 1], style: context.textos.labelLarge)),
              ),
          ]),
          SizedBox(
            width: _anchoHoras + _anchoDia * dias,
            height: alto,
            child: Stack(children: [
              for (var m = inicio; m <= fin; m += 30)
                Positioned(
                  top: (m - inicio) / 30 * media,
                  left: 0,
                  right: 0,
                  child: Row(children: [
                    SizedBox(
                      width: _anchoHoras,
                      child: Text(m % 60 == 0 ? Fechas.hhmm(m) : '',
                          style: context.textos.labelSmall, textAlign: TextAlign.center),
                    ),
                    Expanded(child: Divider(height: 1, color: context.colors.outlineVariant)),
                  ]),
                ),
              for (final c in clases.where((c) => c.clase.diaSemana <= dias))
                Positioned(
                  left: _anchoHoras + (c.clase.diaSemana - 1) * _anchoDia + 2,
                  width: _anchoDia - 4,
                  top: (Fechas.minutos(c.clase.horaInicio) - inicio) / 30 * media,
                  height: (Fechas.minutos(c.clase.horaFin) - Fechas.minutos(c.clase.horaInicio)) / 30 * media - 2,
                  child: Semantics(
                    button: onTap != null,
                    label: '${c.materia.nombre}, ${HorarioAcademico.nombreDia(c.clase.diaSemana)} '
                        '${c.clase.horaInicio} a ${c.clase.horaFin}, salón ${c.clase.salon}',
                    excludeSemantics: true,
                    child: Material(
                      color: context.palette.colorDeMateria(c.materia.nombre),
                      borderRadius: BorderRadius.circular(10),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: onTap == null ? null : () => onTap!(c),
                        child: Padding(
                          padding: const EdgeInsets.all(6),
                          child: Text(
                            '${c.materia.nombre}\n${c.clase.salon}',
                            overflow: TextOverflow.fade,
                            style: context.textos.labelSmall?.copyWith(color: context.palette.sobreMateria),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ]),
          ),
        ]),
      ),
    );
  }
}
