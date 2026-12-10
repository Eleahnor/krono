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
import '../../../domain/rules/reglas_cita.dart';
import '../../auth/viewmodels/sesion_viewmodel.dart';
import '../../profesores/views/buscador_profesores_view.dart';
import '../viewmodels/citas_viewmodel.dart';

/// Con quién se agenda la cita (RF-19).
enum _Asistentes { solo, equipoTT, equipoClase, grupo }

/// Solicitud de cita del alumno (RF-17, RF-18, RF-19, RF-20).
///
/// Paso a paso en una sola pantalla: profesor → propósito → asistentes →
/// hueco libre (según franjas, anticipación y horarios ocupados) → motivo.
class SolicitarCitaView extends ConsumerStatefulWidget {
  final String? profesorId;
  final String? ttId;
  final String? equipoId;

  const SolicitarCitaView({super.key, this.profesorId, this.ttId, this.equipoId});

  @override
  ConsumerState<SolicitarCitaView> createState() => _SolicitarCitaViewState();
}

class _SolicitarCitaViewState extends ConsumerState<SolicitarCitaView> {
  final _formKey = GlobalKey<FormState>();
  final _motivo = TextEditingController();
  final _otro = TextEditingController();

  String? _profesorId;
  PropositoCita _proposito = PropositoCita.asesoriaPersonal;
  _Asistentes _asistentes = _Asistentes.solo;
  String? _ttId;
  String? _equipoId;
  String? _grupoId;
  DateTime? _hueco;
  DateTime? _diaSeleccionado;
  int _dias = 14;
  bool _repetir = false;
  int _semanas = 4;
  bool _enviando = false;
  Future<List<DateTime>>? _huecos;

  @override
  void initState() {
    super.initState();
    _profesorId = widget.profesorId;
    _ttId = widget.ttId;
    _equipoId = widget.equipoId;
    if (_ttId != null) {
      _asistentes = _Asistentes.equipoTT;
      _proposito = PropositoCita.revisionTT;
    } else if (_equipoId != null) {
      _asistentes = _Asistentes.equipoClase;
      _proposito = PropositoCita.asesoriaGrupal;
    }
  }

  @override
  void dispose() {
    _motivo.dispose();
    _otro.dispose();
    super.dispose();
  }

  void _cargarHuecos(Usuario profesor) {
    setState(() {
      _hueco = null;
      _huecos = ref.read(citasProvider.notifier).huecos(profesor, dias: _dias);
    });
  }

  void _seleccionar(Catalogo cat, String id) {
    setState(() {
      _profesorId = id;
      _grupoId = null;
      _diaSeleccionado = null;
    });
    final p = cat.usuario(id);
    if (p != null) _cargarHuecos(p);
  }

  Future<void> _buscarOtro(Catalogo cat) async {
    final id = await Navigator.push<String>(
      context,
      MaterialPageRoute(builder: (_) => const BuscadorProfesoresView(seleccionar: true)),
    );
    if (id != null && mounted) _seleccionar(cat, id);
  }

  /// Datos de asistentes y contexto según la opción elegida.
  ({List<String> alumnos, String? tt, String? equipo, String? grupo}) _destino(Catalogo cat, Usuario yo) {
    final compartidos = _profesorId == null ? const [] : cat.gruposEnComun(yo.id, _profesorId!);
    final grupo = _grupoId ?? compartidos.firstOrNull?.id;
    switch (_asistentes) {
      case _Asistentes.equipoTT:
        final tt = cat.tt(_ttId);
        return (alumnos: tt?.alumnoIds ?? [yo.id], tt: tt?.id, equipo: null, grupo: null);
      case _Asistentes.equipoClase:
        final eq = cat.equipos.where((e) => e.id == _equipoId).firstOrNull;
        return (alumnos: eq?.integranteIds ?? [yo.id], tt: null, equipo: eq?.id, grupo: grupo);
      case _Asistentes.grupo:
        return (alumnos: grupo == null ? [yo.id] : cat.integrantesDeGrupo(grupo), tt: null, equipo: null, grupo: grupo);
      case _Asistentes.solo:
        return (alumnos: [yo.id], tt: null, equipo: null, grupo: grupo);
    }
  }

  Future<void> _enviar(Catalogo cat, Usuario yo) async {
    final profesor = cat.usuario(_profesorId);
    if (profesor == null) {
      Avisos.info(context, 'Elige un profesor.');
      return;
    }
    if (!_formKey.currentState!.validate()) return;
    if (_hueco == null) {
      Avisos.info(context, 'Elige un horario disponible.');
      return;
    }
    final d = _destino(cat, yo);
    setState(() => _enviando = true);
    try {
      final r = await ref.read(citasProvider.notifier).solicitar(SolicitudCita(
            profesor: profesor,
            fecha: _hueco!,
            proposito: _proposito,
            propositoOtro: _otro.text,
            motivo: _motivo.text,
            alumnoIds: d.alumnos,
            grupoId: d.grupo,
            ttId: d.tt,
            equipoId: d.equipo,
            semanas: _repetir ? _semanas : 1,
          ));
      if (!mounted) return;
      if (r.omitidas > 0) {
        await showDialog<void>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: Text('Se enviaron ${r.creadas} de ${r.creadas + r.omitidas} citas'),
            content: Text('Algunas fechas no estaban disponibles.\n${r.aviso ?? ''}'),
            actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Entendido'))],
          ),
        );
      } else {
        Avisos.exito(context, 'Solicitud enviada. Te avisaremos cuando responda.');
      }
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) Avisos.error(context, e);
      // Un conflicto (franja recién ocupada) obliga a recargar los huecos.
      if (mounted) _cargarHuecos(profesor);
    } finally {
      if (mounted) setState(() => _enviando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final catAsync = ref.watch(catalogoProvider);
    final yo = ref.watch(usuarioActualProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Solicitar cita')),
      body: AsyncVista(
        valor: catAsync,
        datos: (cat) {
          final profesor = cat.usuario(_profesorId);
          if (profesor != null && _huecos == null) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted && _huecos == null) _cargarHuecos(profesor);
            });
          }
          return Form(
            key: _formKey,
            autovalidateMode: AutovalidateMode.onUserInteraction,
            child: ListView(
              padding: const EdgeInsets.only(bottom: 32),
              children: [
                _seccionProfesor(cat, yo, profesor),
                if (profesor != null) ...[
                  _seccionProposito(),
                  _seccionAsistentes(cat, yo, profesor),
                  _seccionHorario(profesor),
                  _seccionMotivo(),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                    child: FilledButton.icon(
                      onPressed: _enviando ? null : () => _enviar(cat, yo),
                      icon: _enviando
                          ? const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2))
                          : const Icon(Icons.send),
                      label: Text(_repetir ? 'Enviar $_semanas solicitudes' : 'Enviar solicitud'),
                    ),
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _seccionProfesor(Catalogo cat, Usuario yo, Usuario? profesor) {
    if (profesor != null) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const TituloSeccion('1. Profesor'),
        Card(
          child: ListTile(
            leading: AvatarUsuario(usuario: profesor),
            title: Text(profesor.nombreMostrar),
            subtitle: Text([
              if (profesor.cubiculo != null) 'Cubículo ${profesor.cubiculo}',
              'Anticipación mínima: ${profesor.anticipacionHoras} h',
            ].join('\n')),
            isThreeLine: true,
            trailing: widget.profesorId == null
                ? IconButton(
                    tooltip: 'Cambiar profesor',
                    icon: const Icon(Icons.swap_horiz),
                    onPressed: () => setState(() {
                      _profesorId = null;
                      _huecos = null;
                      _hueco = null;
                    }),
                  )
                : null,
          ),
        ),
      ]);
    }
    // RNF-03: la lista "Mis profesores" se elige con un solo toque.
    final vinculos = cat.profesoresDeAlumno(yo);
    String etiqueta(VinculoProfesor v) => switch (v) {
          VinculoProfesor.clase => 'Clase',
          VinculoProfesor.tt => 'Trabajo Terminal',
          VinculoProfesor.tutor => 'Tutor',
        };
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const TituloSeccion('1. ¿Con quién?'),
      if (vinculos.isEmpty)
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 16),
          child: Text('Aún no tienes profesores vinculados por horario, TT o tutoría.'),
        ),
      for (final e in vinculos.entries)
        if (cat.usuario(e.key) case final p?)
          Card(
            child: ListTile(
              leading: AvatarUsuario(usuario: p),
              title: Text(p.nombreMostrar),
              subtitle: Text(e.value.map(etiqueta).join(' · ')),
              trailing: EstadoProfesorChip(p.estadoProfesor),
              onTap: () => _seleccionar(cat, p.id),
            ),
          ),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
        child: OutlinedButton.icon(
          onPressed: () => _buscarOtro(cat),
          icon: const Icon(Icons.person_search),
          label: const Text('Buscar a otro profesor'),
        ),
      ),
    ]);
  }

  Widget _seccionProposito() => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const TituloSeccion('2. Propósito'),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Wrap(spacing: 8, runSpacing: 4, children: [
              for (final p in PropositoCita.values)
                ChoiceChip(
                  label: Text(p.etiqueta),
                  selected: _proposito == p,
                  onSelected: (_) => setState(() {
                    _proposito = p;
                    if (p != PropositoCita.asesoriaGrupal && _asistentes == _Asistentes.grupo) {
                      _asistentes = _Asistentes.solo;
                    }
                  }),
                ),
            ]),
          ),
          if (_proposito == PropositoCita.otro)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: TextFormField(
                controller: _otro,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(labelText: '¿Cuál es el propósito?'),
                validator: (v) => (v ?? '').trim().isEmpty ? 'Describe el propósito' : null,
              ),
            ),
        ],
      );

  Widget _seccionAsistentes(Catalogo cat, Usuario yo, Usuario profesor) {
    final tts = cat.ttsDe(yo.id).where((t) => t.responsable == yo.id && t.profesores.contains(profesor.id)).toList();
    final equipos = cat.equiposDe(yo.id).where((e) => e.liderId == yo.id).toList();
    final grupos = cat.gruposEnComun(yo.id, profesor.id);
    final d = _destino(cat, yo);
    final contexto = ReglasCita.contextoPara(
      esEquipoTT: d.tt != null,
      esDeClase: d.grupo != null,
      esTutorado: yo.tutorId == profesor.id,
    );
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const TituloSeccion('3. Asistentes'),
      RadioGroup<_Asistentes>(
        groupValue: _asistentes,
        onChanged: (v) => setState(() {
          _asistentes = v!;
          if (v == _Asistentes.equipoTT) {
            _ttId ??= tts.firstOrNull?.id;
            _proposito = PropositoCita.revisionTT;
          }
          if (v == _Asistentes.equipoClase) _equipoId ??= equipos.firstOrNull?.id;
          if (v == _Asistentes.grupo) _proposito = PropositoCita.asesoriaGrupal;
        }),
        child: Column(children: [
          const RadioListTile(value: _Asistentes.solo, title: Text('Solo yo')),
          if (tts.isNotEmpty)
            RadioListTile(
              value: _Asistentes.equipoTT,
              title: const Text('Mi equipo de Trabajo Terminal'),
              subtitle: Text(tts.map((t) => t.folio).join(', ')),
            ),
          if (equipos.isNotEmpty)
            RadioListTile(
              value: _Asistentes.equipoClase,
              title: const Text('Mi equipo de clase'),
              subtitle: Text(equipos.map((e) => e.nombre).join(', ')),
            ),
          if (grupos.isNotEmpty && _proposito == PropositoCita.asesoriaGrupal)
            RadioListTile(
              value: _Asistentes.grupo,
              title: const Text('Todo mi grupo (asesoría grupal)'),
              subtitle: Text(grupos.map((g) => g.clave).join(', ')),
            ),
        ]),
      ),
      if (grupos.length > 1 && _asistentes != _Asistentes.equipoTT)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: DropdownButtonFormField<String>(
            initialValue: _grupoId ?? grupos.first.id,
            decoration: const InputDecoration(labelText: 'Grupo'),
            items: [
              for (final g in grupos)
                DropdownMenuItem(value: g.id, child: Text('${g.clave} · ${cat.materia(g.materiaId)?.nombre ?? ''}')),
            ],
            onChanged: (v) => setState(() => _grupoId = v),
          ),
        ),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
        child: Row(children: [
          const Icon(Icons.label_outline, size: 18),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              'Llegará etiquetada como: ${contexto.etiqueta}'
              '${d.alumnos.length > 1 ? ' · ${d.alumnos.length} asistentes' : ''}',
              style: context.textos.bodySmall,
            ),
          ),
        ]),
      ),
    ]);
  }

  Widget _seccionHorario(Usuario profesor) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TituloSeccion(
            '4. Horario disponible',
            accion: IconButton(
              tooltip: 'Actualizar horarios',
              icon: const Icon(Icons.refresh),
              onPressed: () => _cargarHuecos(profesor),
            ),
          ),
          FutureBuilder<List<DateTime>>(
            future: _huecos,
            builder: (context, snap) {
              if (snap.connectionState != ConnectionState.done) {
                return const Padding(padding: EdgeInsets.all(24), child: VistaCargando(mensaje: 'Buscando horarios libres'));
              }
              if (snap.hasError) {
                return VistaError(error: snap.error!, reintentar: () => _cargarHuecos(profesor));
              }
              final huecos = snap.data ?? [];
              if (huecos.isEmpty) {
                return VistaVacia(
                  icono: Icons.event_busy,
                  titulo: 'Sin horarios libres en los próximos $_dias días',
                  mensaje: 'El profesor no tiene franjas disponibles o ya están ocupadas.',
                  accion: _dias < 180
                      ? OutlinedButton(
                          onPressed: () {
                            _dias = (_dias + 28).clamp(14, 180);
                            _cargarHuecos(profesor);
                          },
                          child: const Text('Buscar más adelante'),
                        )
                      : null,
                );
              }
              final dias = <DateTime>{for (final h in huecos) Fechas.soloDia(h)}.toList()..sort();
              final dia = _diaSeleccionado != null && dias.any((d) => Fechas.mismoDia(d, _diaSeleccionado!))
                  ? _diaSeleccionado!
                  : dias.first;
              final delDia = huecos.where((h) => Fechas.mismoDia(h, dia)).toList();
              return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                SizedBox(
                  height: 56,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    children: [
                      for (final d in dias)
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: ChoiceChip(
                            label: Text(Fechas.dia(d)),
                            selected: Fechas.mismoDia(d, dia),
                            onSelected: (_) => setState(() {
                              _diaSeleccionado = d;
                              _hueco = null;
                            }),
                          ),
                        ),
                      if (_dias < 180)
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: ActionChip(
                            avatar: const Icon(Icons.add, size: 18),
                            label: const Text('Más fechas'),
                            onPressed: () {
                              _dias = (_dias + 28).clamp(14, 180);
                              _cargarHuecos(profesor);
                            },
                          ),
                        ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  child: Wrap(spacing: 8, runSpacing: 8, children: [
                    for (final h in delDia)
                      ChoiceChip(
                        label: Text(Fechas.hora(h)),
                        selected: _hueco == h,
                        onSelected: (_) => setState(() => _hueco = h),
                      ),
                  ]),
                ),
                if (_hueco != null)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Text('Elegiste: ${Fechas.larga(_hueco!)}', style: context.textos.bodyMedium),
                  ),
                SwitchListTile(
                  title: const Text('Repetir cada semana'),
                  subtitle: const Text('Cita recurrente dentro del semestre'),
                  value: _repetir,
                  onChanged: (v) => setState(() => _repetir = v),
                ),
                if (_repetir)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Row(children: [
                      const Text('Semanas:'),
                      Expanded(
                        child: Slider(
                          value: _semanas.toDouble(),
                          min: 2,
                          max: 16,
                          divisions: 14,
                          label: '$_semanas',
                          semanticFormatterCallback: (v) => '${v.round()} semanas',
                          onChanged: (v) => setState(() => _semanas = v.round()),
                        ),
                      ),
                      Text('$_semanas'),
                    ]),
                  ),
              ]);
            },
          ),
        ],
      );

  Widget _seccionMotivo() => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const TituloSeccion('5. Motivo'),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: TextFormField(
              controller: _motivo,
              maxLines: 3,
              maxLength: 300,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Describe brevemente qué necesitas',
                alignLabelWithHint: true,
              ),
              validator: (v) => (v ?? '').trim().length < 5 ? 'Escribe al menos 5 caracteres' : null,
            ),
          ),
        ],
      );
}
