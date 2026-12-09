import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/campus.dart';
import '../../../core/utils/fechas.dart';
import '../../../core/widgets/comunes.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/vistas_estado.dart';
import '../../../data/providers.dart';
import '../../../domain/models/catalogo.dart';
import '../../../domain/models/cita.dart';
import '../../../domain/models/usuario.dart';
import '../../../domain/rules/reglas_cita.dart';
import '../../../services/recordatorio_service.dart';
import '../../auth/viewmodels/sesion_viewmodel.dart';
import '../../croquis/views/croquis_view.dart';
import '../viewmodels/citas_viewmodel.dart';
import '../widgets/cita_widgets.dart';
import 'qr_asistencia_view.dart';

/// Vista de detalle de una cita con las acciones permitidas según el rol y
/// el estado (RF-20, RF-21, RF-24, RF-25, RF-28).
class CitaDetalleView extends ConsumerWidget {
  final String citaId;
  const CitaDetalleView({super.key, required this.citaId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cita = ref.watch(citaPorIdProvider(citaId));
    final catAsync = ref.watch(catalogoProvider);
    final cargando = ref.watch(citasProvider).isLoading && cita == null;
    return Scaffold(
      appBar: AppBar(title: const Text('Detalle de la cita')),
      body: cargando
          ? const VistaCargando()
          : cita == null
              ? const VistaVacia(
                  icono: Icons.search_off,
                  titulo: 'Cita no disponible',
                  mensaje: 'Es posible que ya no participes en ella o que se haya eliminado.',
                )
              : AsyncVista(valor: catAsync, datos: (cat) => _Contenido(cita: cita, cat: cat)),
    );
  }
}

class _Contenido extends ConsumerWidget {
  final Cita cita;
  final Catalogo cat;
  const _Contenido({required this.cita, required this.cat});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final yo = ref.watch(usuarioActualProvider);
    final profesor = cat.usuario(cita.profesorId);
    final grupo = cat.grupo(cita.grupoId);
    final tt = cat.tt(cita.ttId);
    final equipo = cat.equipos.where((e) => e.id == cita.equipoId).firstOrNull;
    final ahora = DateTime.now();
    return ListView(
      padding: const EdgeInsets.only(bottom: 32),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: Text(cita.propositoTexto, style: context.textos.headlineSmall)),
            EstadoChip(cita.estado),
          ]),
        ),
        ListTile(
          leading: const Icon(Icons.event),
          title: Text(Fechas.larga(cita.fechaHora)),
          subtitle: Text('${cita.duracionMin} min · ${Fechas.relativa(cita.fechaHora, ahora: ahora)}'
              '${cita.serieId != null ? ' · recurrente' : ''}'),
        ),
        if (cita.lugar != null)
          ListTile(
            leading: const Icon(Icons.place_outlined),
            title: Text(descripcionSalon(cita.lugar!)),
            trailing: UbicacionEscom.desde(cita.lugar) == null
                ? null
                : IconButton(
                    tooltip: 'Ver en el croquis',
                    icon: const Icon(Icons.map_outlined),
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => CroquisView(ubicacion: cita.lugar, titulo: 'Lugar de la cita')),
                    ),
                  ),
          ),
        ListTile(
          leading: const Icon(Icons.label_outline),
          title: Text(cita.contexto.etiqueta),
          subtitle: Text([
            if (grupo != null) 'Grupo ${grupo.clave} · ${cat.materia(grupo.materiaId)?.nombre ?? ''}',
            if (tt != null) 'TT ${tt.folio} · ${tt.titulo}',
            if (equipo != null) 'Equipo ${equipo.nombre}',
          ].join('\n').ifEmpty('Sin contexto adicional')),
        ),
        if (cita.motivo.isNotEmpty)
          ListTile(leading: const Icon(Icons.notes), title: const Text('Motivo'), subtitle: Text(cita.motivo)),
        if (cita.respuesta != null)
          ListTile(
            leading: const Icon(Icons.chat_bubble_outline),
            title: const Text('Mensaje'),
            subtitle: Text(cita.respuesta!),
          ),
        if (cita.propuestaFecha != null) _Propuesta(cita: cita, cat: cat, yo: yo),
        const TituloSeccion('Participantes'),
        if (profesor != null)
          ListTile(
            leading: AvatarUsuario(usuario: profesor),
            title: Text(profesor.nombreMostrar),
            subtitle: Text(profesor.rol.etiqueta),
            trailing: EstadoProfesorChip(profesor.estadoProfesor),
          ),
        for (final id in cita.alumnoIds)
          if (cat.usuario(id) case final a?)
            ListTile(
              leading: AvatarUsuario(usuario: a),
              title: Text(a.nombre),
              subtitle: Text(id == cita.solicitanteId ? 'Responsable · ${a.identificador}' : a.identificador),
              trailing: cita.asistentes.contains(id)
                  ? Tooltip(
                      message: 'Asistencia registrada',
                      child: Icon(Icons.verified, color: context.palette.exito, semanticLabel: 'Asistencia registrada'),
                    )
                  : null,
            ),
        if (cita.cierres.isNotEmpty) ...[
          const TituloSeccion('Encuesta de cierre'),
          for (final c in cita.cierres)
            ListTile(
              leading: const Icon(Icons.fact_check_outlined),
              title: Text(cat.nombreDe(c.usuarioId)),
              subtitle: Text([
                c.lugarRespetado ? 'Lugar respetado' : 'Lugar NO respetado',
                c.duracionAdecuada ? 'Duración adecuada' : 'Duración NO adecuada',
                if (c.observaciones != null) c.observaciones!,
              ].join(' · ')),
            ),
        ],
        if (cita.estado == EstadoCita.aceptada && cita.fechaHora.isAfter(ahora)) _Alertas(cita: cita),
        const SizedBox(height: 8),
        _Acciones(cita: cita, yo: yo, profesor: profesor),
      ],
    );
  }
}

extension on String {
  String ifEmpty(String otro) => isEmpty ? otro : this;
}

class _Propuesta extends StatelessWidget {
  final Cita cita;
  final Catalogo cat;
  final Usuario yo;
  const _Propuesta({required this.cita, required this.cat, required this.yo});

  @override
  Widget build(BuildContext context) {
    final esContrapropuesta = cita.estado == EstadoCita.rechazada;
    return Card(
      color: context.colors.tertiaryContainer,
      child: ListTile(
        leading: Icon(Icons.event_repeat, color: context.colors.onTertiaryContainer),
        title: Text(
          esContrapropuesta ? 'Contrapropuesta del profesor' : 'Propuesta de nuevo horario',
          style: TextStyle(color: context.colors.onTertiaryContainer),
        ),
        subtitle: Text(
          '${Fechas.larga(cita.propuestaFecha!)}\nPropuesta por ${cita.propuestaDeId == yo.id ? 'ti' : cat.nombreDe(cita.propuestaDeId)}',
          style: TextStyle(color: context.colors.onTertiaryContainer),
        ),
        isThreeLine: true,
      ),
    );
  }
}

/// Recordatorios: 1 semana y 1 día por defecto + alertas personalizadas (RF-21).
class _Alertas extends ConsumerWidget {
  final Cita cita;
  const _Alertas({required this.cita});

  static const _opciones = <(String, int)>[
    ('15 minutos antes', 15),
    ('30 minutos antes', 30),
    ('1 hora antes', 60),
    ('3 horas antes', 180),
    ('2 días antes', 2880),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final alertas = (ref.watch(alertasProvider).value ?? []).where((a) => a.citaId == cita.id).toList();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const TituloSeccion('Recordatorios'),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Wrap(spacing: 8, runSpacing: 4, children: [
          for (final m in Recordatorios.porDefectoMinutos)
            Chip(avatar: const Icon(Icons.notifications_active_outlined, size: 18), label: Text(m == 1440 ? '1 día antes' : '1 semana antes')),
          for (final a in alertas)
            InputChip(
              avatar: const Icon(Icons.alarm, size: 18),
              label: Text(a.etiqueta),
              onDeleted: () => Avisos.ejecutar(context, () => ref.read(citasProvider.notifier).eliminarAlerta(a)),
              deleteButtonTooltipMessage: 'Quitar alerta',
            ),
          ActionChip(
            avatar: const Icon(Icons.add_alarm, size: 18),
            label: const Text('Agregar alerta'),
            onPressed: () async {
              final minutos = await showModalBottomSheet<int>(
                context: context,
                showDragHandle: true,
                builder: (ctx) => SafeArea(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    for (final (texto, m) in _opciones)
                      ListTile(title: Text(texto), onTap: () => Navigator.pop(ctx, m)),
                  ]),
                ),
              );
              if (minutos == null || !context.mounted) return;
              await Avisos.ejecutar(
                context,
                () => ref.read(citasProvider.notifier).agregarAlerta(cita, minutos),
                exito: 'Alerta agregada',
              );
            },
          ),
        ]),
      ),
    ]);
  }
}

/// Botones de acción según rol y estado.
class _Acciones extends ConsumerWidget {
  final Cita cita;
  final Usuario yo;
  final Usuario? profesor;
  const _Acciones({required this.cita, required this.yo, required this.profesor});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final vm = ref.read(citasProvider.notifier);
    final esProfesor = cita.profesorId == yo.id;
    final esResponsable = cita.solicitanteId == yo.id && !esProfesor;
    final esAsistente = cita.alumnoIds.contains(yo.id);
    final ahora = DateTime.now();
    final yaInicio = !ahora.isBefore(cita.fechaHora);
    final reglas = ReglasCita(ahora);
    final botones = <Widget>[];

    Widget boton(String texto, IconData icono, Future<void> Function() accion,
            {bool principal = false, bool peligro = false}) =>
        principal
            ? FilledButton.icon(onPressed: accion, icon: Icon(icono), label: Text(texto))
            : OutlinedButton.icon(
                onPressed: accion,
                icon: Icon(icono),
                label: Text(texto),
                style: peligro ? OutlinedButton.styleFrom(foregroundColor: context.colors.error) : null,
              );

    Future<void> correr(Future<void> Function() f, String exito) async {
      await Avisos.ejecutar(context, f, exito: exito);
    }

    Future<void> cancelar() async {
      final ok = await Avisos.confirmar(
        context,
        titulo: '¿Cancelar la cita?',
        mensaje: esProfesor
            ? 'Se avisará a los alumnos.'
            : 'Recuerda que el profesor pide ${profesor?.anticipacionHoras ?? 24} h de anticipación para cancelar.',
        confirmar: 'Cancelar cita',
      );
      if (!ok || !context.mounted) return;
      final motivo = await Avisos.pedirTexto(context, titulo: 'Motivo de la cancelación');
      if (motivo == null) return;
      await correr(() => vm.cancelar(cita, motivo: motivo), 'Cita cancelada');
    }

    Future<void> proponer() async {
      final fecha = await Avisos.elegirFechaHora(context, inicial: cita.fechaHora, ayuda: 'Nuevo horario');
      if (fecha == null || !context.mounted) return;
      final mensaje = await Avisos.pedirTexto(context, titulo: 'Mensaje para la otra parte');
      if (mensaje == null) return;
      await correr(() => vm.proponerReagenda(cita, fecha, mensaje: mensaje), 'Propuesta enviada');
    }

    // ---------------------------------------------------------------- profesor
    if (esProfesor) {
      switch (cita.estado) {
        case EstadoCita.pendiente:
          botones.addAll([
            boton('Aceptar', Icons.check, principal: true, () async {
              final msg = await Avisos.pedirTexto(context, titulo: 'Aceptar cita', confirmar: 'Aceptar');
              if (msg == null) return;
              await correr(() => vm.aceptar(cita, mensaje: msg), 'Cita aceptada');
            }),
            boton('Rechazar', Icons.close, peligro: true, () => _rechazar(context, vm)),
          ]);
        case EstadoCita.aceptada when !yaInicio:
          botones.addAll([
            boton('Proponer otro horario', Icons.edit_calendar, proponer),
            boton('Cancelar', Icons.event_busy, cancelar, peligro: true),
          ]);
        case EstadoCita.aceptada:
          botones.add(boton('QR de asistencia', Icons.qr_code_2, principal: true, () async {
            await Navigator.push(context, MaterialPageRoute(builder: (_) => QrAsistenciaView(citaId: cita.id)));
          }));
        case EstadoCita.reagendada when cita.propuestaDeId != yo.id:
          botones.addAll(_responderReagenda(boton, correr, vm));
        case EstadoCita.reagendada:
          botones.add(boton('Cancelar', Icons.event_busy, cancelar, peligro: true));
        default:
          break;
      }
    }

    // ---------------------------------------------------------------- alumno
    if (esResponsable) {
      switch (cita.estado) {
        case EstadoCita.pendiente:
          botones.add(boton('Cancelar solicitud', Icons.event_busy, cancelar, peligro: true));
        case EstadoCita.rechazada when cita.propuestaFecha != null:
          botones.addAll([
            boton('Aceptar contrapropuesta', Icons.check, principal: true,
                () => correr(() => vm.aceptarContrapropuesta(cita), 'Cita confirmada')),
            boton('Declinar', Icons.close, cancelar, peligro: true),
          ]);
        case EstadoCita.aceptada when !yaInicio:
          botones.addAll([
            boton('Proponer otro horario', Icons.edit_calendar, proponer),
            boton('Cancelar', Icons.event_busy, cancelar, peligro: true),
          ]);
        case EstadoCita.reagendada when cita.propuestaDeId != yo.id:
          botones.addAll(_responderReagenda(boton, correr, vm));
        default:
          break;
      }
    }

    // ---------------------------------------------------------------- cierre
    if (cita.estado == EstadoCita.aceptada && yaInicio) {
      if (esAsistente && !esProfesor) {
        botones.add(boton('Registrar asistencia (QR)', Icons.qr_code_scanner, () async {
          final leido = await EscanerQrView.abrir(
            context,
            titulo: 'Asistencia',
            instrucciones: 'Escanea el QR que muestra el profesor.',
          );
          if (leido == null || !context.mounted) return;
          await correr(() => vm.registrarAsistencia(leido), 'Asistencia registrada');
        }));
      }
      if (ReglasCita.participaEnCierre(cita, yo.id) && cita.cierreDe(yo.id) == null && reglas.puedeCerrar(cita)) {
        botones.add(boton('Responder encuesta de cierre', Icons.fact_check, principal: true,
            () => _encuesta(context, vm)));
      }
      if (esAsistente && !esProfesor) {
        botones.add(boton('Reportar que no se realizó', Icons.report_outlined, peligro: true, () async {
          final ok = await Avisos.confirmar(
            context,
            titulo: '¿La cita no se realizó?',
            mensaje: 'La cita se marcará como cancelada y se avisará al profesor.',
            confirmar: 'Reportar',
          );
          if (!ok || !context.mounted) return;
          final detalle = await Avisos.pedirTexto(context, titulo: '¿Qué pasó?');
          if (detalle == null) return;
          await correr(() => vm.reportarNoRealizada(cita, detalle: detalle), 'Reporte enviado');
        }));
      }
    }

    if (botones.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [for (final b in botones) Padding(padding: const EdgeInsets.only(top: 8), child: b)],
      ),
    );
  }

  List<Widget> _responderReagenda(
    Widget Function(String, IconData, Future<void> Function(), {bool principal, bool peligro}) boton,
    Future<void> Function(Future<void> Function(), String) correr,
    CitasViewModel vm,
  ) =>
      [
        boton('Aceptar nuevo horario', Icons.check, principal: true,
            () => correr(() => vm.responderReagenda(cita, aceptar: true), 'Nuevo horario confirmado')),
        boton('Mantener horario original', Icons.undo,
            () => correr(() => vm.responderReagenda(cita, aceptar: false), 'Se mantiene el horario')),
      ];

  Future<void> _rechazar(BuildContext context, CitasViewModel vm) async {
    final motivo = await Avisos.pedirTexto(context, titulo: 'Motivo del rechazo', confirmar: 'Continuar');
    if (motivo == null || !context.mounted) return;
    final proponer = await Avisos.confirmar(
      context,
      titulo: '¿Enviar contrapropuesta?',
      mensaje: 'Puedes sugerir otro horario al alumno.',
      confirmar: 'Elegir horario',
      destructiva: false,
    );
    DateTime? fecha;
    if (proponer && context.mounted) {
      fecha = await Avisos.elegirFechaHora(context, inicial: cita.fechaHora, ayuda: 'Contrapropuesta');
    }
    if (!context.mounted) return;
    await Avisos.ejecutar(
      context,
      () => vm.rechazar(cita, motivo: motivo, contrapropuesta: fecha),
      exito: fecha == null ? 'Solicitud rechazada' : 'Contrapropuesta enviada',
    );
  }

  Future<void> _encuesta(BuildContext context, CitasViewModel vm) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _EncuestaSheet(cita: cita, vm: vm),
    );
  }
}

/// Encuesta breve de cierre mutuo (RF-25, RN-09).
class _EncuestaSheet extends StatefulWidget {
  final Cita cita;
  final CitasViewModel vm;
  const _EncuestaSheet({required this.cita, required this.vm});

  @override
  State<_EncuestaSheet> createState() => _EncuestaSheetState();
}

class _EncuestaSheetState extends State<_EncuestaSheet> {
  bool _lugar = true;
  bool _duracion = true;
  final _obs = TextEditingController();
  bool _enviando = false;

  @override
  void dispose() {
    _obs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: SafeArea(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text('Encuesta de cierre', style: context.textos.titleLarge),
            ),
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 4, 16, 8),
              child: Text('La cita pasa a Finalizada cuando ambas partes confirman y responden.'),
            ),
            SwitchListTile(
              title: const Text('¿Se respetó el lugar acordado?'),
              value: _lugar,
              onChanged: (v) => setState(() => _lugar = v),
            ),
            SwitchListTile(
              title: const Text('¿La duración fue adecuada?'),
              value: _duracion,
              onChanged: (v) => setState(() => _duracion = v),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: TextField(
                controller: _obs,
                maxLines: 3,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(labelText: 'Observaciones (opcional)'),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: FilledButton(
                onPressed: _enviando
                    ? null
                    : () async {
                        setState(() => _enviando = true);
                        final ok = await Avisos.ejecutar(
                          context,
                          () => widget.vm.cerrar(
                            widget.cita,
                            lugarRespetado: _lugar,
                            duracionAdecuada: _duracion,
                            observaciones: _obs.text,
                          ),
                          exito: 'Gracias, encuesta registrada',
                        );
                        if (!context.mounted) return;
                        if (ok) {
                          Navigator.pop(context);
                        } else {
                          setState(() => _enviando = false);
                        }
                      },
                child: const Text('Confirmar y enviar'),
              ),
            ),
          ]),
        ),
      );
}
