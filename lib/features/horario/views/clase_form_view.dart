import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/horario_academico.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/campus.dart';
import '../../../core/utils/validadores.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/vistas_estado.dart';
import '../../../data/providers.dart';
import '../../../domain/models/catalogo.dart';
import '../../auth/viewmodels/sesion_viewmodel.dart';
import '../../profesores/views/buscador_profesores_view.dart';
import '../viewmodels/horario_viewmodel.dart';

/// Captura manual de una clase (RF-07) con validación en tiempo real y
/// autocompletado cuando ya existe el registro Grupo + Materia.
class ClaseFormView extends ConsumerStatefulWidget {
  final ClaseVista? editar;
  const ClaseFormView({super.key, this.editar});

  @override
  ConsumerState<ClaseFormView> createState() => _ClaseFormViewState();
}

class _ClaseFormViewState extends ConsumerState<ClaseFormView> {
  final _formKey = GlobalKey<FormState>();
  late final _materia = TextEditingController(
    text: widget.editar?.materia.nombre ?? '',
  );
  late final _grupo = TextEditingController(
    text: widget.editar?.grupo.clave ?? '',
  );
  late final _salon = TextEditingController(
    text: widget.editar?.clase.salon ?? '',
  );
  late final _periodo = TextEditingController(
    text: widget.editar?.grupo.periodo ?? HorarioAcademico.periodoActual,
  );
  late int _dia = widget.editar?.clase.diaSemana ?? 1;
  late (String, String) _bloque = widget.editar == null
      ? HorarioAcademico.bloques.first
      : (widget.editar!.clase.horaInicio, widget.editar!.clase.horaFin);
  late bool _lab = widget.editar?.clase.esLaboratorio ?? false;
  String? _profesorId;
  bool _guardando = false;
  final List<CapturaClase> _sesiones = [];

  CapturaClase _capturarSesion() {
    return CapturaClase(
      materiaNombre: _materia.text,
      grupoClave: _grupo.text,
      diaSemana: _dia,
      horaInicio: _bloque.$1,
      horaFin: _bloque.$2,
      salon: _salon.text,
      esLaboratorio: _lab,
      periodo: _periodo.text.trim(),
      profesorId: _profesorId,
    );
  }

  bool get _editando => widget.editar != null;

  @override
  void dispose() {
    for (final c in [_materia, _grupo, _salon, _periodo]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _guardar() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _guardando = true);

    final vm = ref.read(horarioViewModelProvider);

    final ok = await Avisos.ejecutar(
      context,
      () => _editando
          ? vm.editar(
              widget.editar!,
              diaSemana: _dia,
              horaInicio: _bloque.$1,
              horaFin: _bloque.$2,
              salon: _salon.text,
              esLaboratorio: _lab,
            )
          : vm.agregarSesiones([
              for (final s in _sesiones)
                CapturaClase(
                  materiaNombre: _materia.text,
                  grupoClave: _grupo.text,
                  diaSemana: s.diaSemana,
                  horaInicio: s.horaInicio,
                  horaFin: s.horaFin,
                  salon: s.salon,
                  esLaboratorio: s.esLaboratorio,
                  periodo: _periodo.text.trim(),
                  profesorId: _profesorId,
                ),
              _capturarSesion(),
            ]),
      exito: _editando ? 'Clase actualizada' : 'Horario semanal registrado',
    );

    if (!mounted) return;

    setState(() => _guardando = false);

    if (ok) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final yo = ref.watch(usuarioActualProvider);
    final bloques = {...HorarioAcademico.bloques, _bloque}.toList();
    return Scaffold(
      appBar: AppBar(title: Text(_editando ? 'Editar clase' : 'Agregar clase')),
      body: AsyncVista(
        valor: ref.watch(catalogoProvider),
        datos: (cat) {
          final existente = _editando
              ? null
              : ref
                    .read(horarioViewModelProvider)
                    .buscarExistente(
                      cat,
                      _materia.text,
                      _grupo.text,
                      periodo: _periodo.text.trim(),
                    );
          final profesor = cat.usuario(_profesorId);
          return Form(
            key: _formKey,
            autovalidateMode: AutovalidateMode.onUserInteraction,
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Autocomplete<String>(
                  initialValue: TextEditingValue(text: _materia.text),
                  optionsBuilder: (v) {
                    final q = v.text.trim().toLowerCase();
                    if (q.isEmpty) return const [];
                    return cat.materias
                        .map((m) => m.nombre)
                        .where((n) => n.toLowerCase().contains(q));
                  },
                  onSelected: (s) => setState(() => _materia.text = s),
                  fieldViewBuilder: (context, ctrl, foco, alEnviar) =>
                      TextFormField(
                        controller: ctrl,
                        focusNode: foco,
                        enabled: !_editando,
                        textCapitalization: TextCapitalization.sentences,
                        decoration: const InputDecoration(
                          labelText: 'Materia',
                          prefixIcon: Icon(Icons.menu_book_outlined),
                        ),
                        validator: (v) =>
                            Validadores.requerido(v, 'La materia'),
                        onChanged: (t) => setState(() => _materia.text = t),
                      ),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _grupo,
                  enabled: !_editando,
                  textCapitalization: TextCapitalization.characters,
                  decoration: const InputDecoration(
                    labelText: 'Grupo',
                    hintText: 'Ej. 3CM1',
                    helperText:
                        'A = Ciencia de Datos, B = IA, C = Sistemas; M/V = turno',
                    prefixIcon: Icon(Icons.groups_outlined),
                  ),
                  validator: Validadores.grupo,
                  onChanged: (_) => setState(() {}),
                ),
                const SizedBox(height: 12),
                if (existente != null && yo.esAlumno) ...[
                  Card(
                    color: context.colors.secondaryContainer,
                    margin: EdgeInsets.zero,
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(
                                Icons.auto_awesome,
                                color: context.colors.onSecondaryContainer,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'Este grupo ya está registrado',
                                  style: context.textos.titleSmall?.copyWith(
                                    color: context.colors.onSecondaryContainer,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          if (existente.profesor != null)
                            Text(
                              'Profesor: ${existente.profesor!.nombreMostrar}',
                            ),
                          for (final s in existente.clases)
                            Text(
                              '${HorarioAcademico.nombreDia(s.diaSemana)} ${s.horaInicio}–${s.horaFin} · '
                              '${descripcionSalon(s.salon)}',
                            ),
                          const SizedBox(height: 8),
                          FilledButton.icon(
                            icon: const Icon(Icons.how_to_reg),
                            label: const Text(
                              'Agregar este grupo a mi horario',
                            ),
                            onPressed: () async {
                              final ok = await Avisos.ejecutar(
                                context,
                                () => ref
                                    .read(horarioViewModelProvider)
                                    .inscribirse(existente.grupo),
                                exito: 'Grupo agregado con sus salones',
                              );
                              if (ok && context.mounted) Navigator.pop(context);
                            },
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    '¿Tienes otra sesión de este grupo? Captúrala abajo.',
                    style: context.textos.bodySmall,
                  ),
                  const SizedBox(height: 12),
                ],
                Text('Día', style: context.textos.labelLarge),
                Wrap(
                  spacing: 6,
                  children: [
                    for (var d = 1; d <= 6; d++)
                      ChoiceChip(
                        label: Text(HorarioAcademico.diasCortos[d - 1]),
                        selected: _dia == d,
                        onSelected: (_) => setState(() => _dia = d),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<(String, String)>(
                  initialValue: _bloque,
                  decoration: const InputDecoration(
                    labelText: 'Horario (bloque de 90 min)',
                    prefixIcon: Icon(Icons.schedule),
                  ),
                  items: [
                    for (final b in bloques)
                      DropdownMenuItem(
                        value: b,
                        child: Text('${b.$1} – ${b.$2}'),
                      ),
                  ],
                  onChanged: (b) => setState(() => _bloque = b!),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _salon,
                  decoration: InputDecoration(
                    labelText: _lab ? 'Laboratorio' : 'Salón',
                    hintText: _lab
                        ? 'Ej. Lab 2'
                        : 'Ej. 1203 (edificio, piso, salón)',
                    prefixIcon: Icon(
                      _lab
                          ? Icons.science_outlined
                          : Icons.meeting_room_outlined,
                    ),
                    helperText: UbicacionEscom.desde(_salon.text) == null
                        ? null
                        : descripcionSalon(_salon.text),
                  ),
                  validator: Validadores.salon,
                  onChanged: (_) => setState(() {}),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Es laboratorio'),
                  value: _lab,
                  onChanged: (v) => setState(() => _lab = v),
                ),
                if (!_editando) ...[
                  TextFormField(
                    controller: _periodo,
                    decoration: const InputDecoration(
                      labelText: 'Periodo',
                      prefixIcon: Icon(Icons.date_range),
                    ),
                    validator: (v) => Validadores.requerido(v, 'El periodo'),
                    onChanged: (_) => setState(() {}),
                  ),
                  if (yo.esAlumno) ...[
                    const SizedBox(height: 8),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.person_outline),
                      title: Text(
                        profesor?.nombreMostrar ?? 'Profesor (opcional)',
                      ),
                      subtitle: const Text(
                        'Vincúlalo para poder pedirle citas',
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () async {
                        final id = await Navigator.push<String>(
                          context,
                          MaterialPageRoute(
                            builder: (_) =>
                                const BuscadorProfesoresView(seleccionar: true),
                          ),
                        );
                        if (id != null) setState(() => _profesorId = id);
                      },
                    ),
                  ],
                ],

                if (!_editando) ...[
                  const SizedBox(height: 16),

                  const Text(
                    'Sesiones semanales adicionales',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),

                  for (var i = 0; i < _sesiones.length; i++)
                    Card(
                      child: ListTile(
                        leading: const Icon(Icons.event_repeat),
                        title: Text(
                          HorarioAcademico.nombreDia(_sesiones[i].diaSemana),
                        ),
                        subtitle: Text(
                          '${_sesiones[i].horaInicio} - '
                          '${_sesiones[i].horaFin}\n'
                          'Salón: ${_sesiones[i].salon}',
                        ),
                        trailing: IconButton(
                          icon: const Icon(Icons.delete_outline),
                          onPressed: _guardando
                              ? null
                              : () => setState(() => _sesiones.removeAt(i)),
                        ),
                      ),
                    ),

                  OutlinedButton.icon(
                    icon: const Icon(Icons.add),
                    label: const Text('Agregar otra sesión semanal'),
                    onPressed: _guardando
                        ? null
                        : () {
                            if (!_formKey.currentState!.validate()) {
                              return;
                            }

                            setState(() {
                              _sesiones.add(_capturarSesion());
                              _salon.clear();
                              _dia = _dia == 6 ? 1 : _dia + 1;
                            });
                          },
                  ),

                  const Text(
                    'Las sesiones se repiten cada semana '
                    'durante el periodo escolar.',
                  ),
                ],

                const SizedBox(height: 16),

                FilledButton(
                  onPressed: _guardando ? null : _guardar,
                  child: Text(
                    _editando
                        ? 'Guardar cambios'
                        : 'Guardar horario (${_sesiones.length + 1} sesiones)',
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
