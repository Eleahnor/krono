import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/horario_academico.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/comunes.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/vistas_estado.dart';
import '../../../data/providers.dart';
import '../../../domain/models/catalogo.dart';
import '../../../domain/models/trabajo_terminal.dart';
import '../../../domain/models/usuario.dart';
import '../../auth/viewmodels/sesion_viewmodel.dart';
import '../viewmodels/tt_viewmodel.dart';
import '../widgets/tt_widgets.dart';

/// Alta o edición manual de un Trabajo Terminal (RF-14) con validación en
/// tiempo real de la integración (RN-06): 1 a 4 alumnos, 1 o 2 directores,
/// 3 sinodales y 1 profesor de seguimiento. La CATT debe capturarlo completo;
/// un profesor puede dejar sinodales y seguimiento pendientes.
class TTFormView extends ConsumerStatefulWidget {
  final TrabajoTerminal? tt;
  const TTFormView({super.key, this.tt});

  @override
  ConsumerState<TTFormView> createState() => _TTFormViewState();
}

class _TTFormViewState extends ConsumerState<TTFormView> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _folio;
  late final TextEditingController _titulo;
  late EtapaTT _etapa;
  late List<String> _alumnos;
  late List<String> _directores;
  late List<String> _sinodales;
  String? _seguimiento;
  String? _responsable;
  bool _guardando = false;
  bool _sucio = false;

  bool get _editando => widget.tt != null;

  @override
  void initState() {
    super.initState();
    final tt = widget.tt;
    final yo = ref.read(usuarioActualProvider);
    _folio = TextEditingController(text: tt?.folio ?? '');
    _titulo = TextEditingController(text: tt?.titulo ?? '');
    _etapa = tt?.etapa ?? EtapaTT.tt1;
    _alumnos = [...?tt?.alumnoIds];
    // Si quien registra es profesor, se propone como director (RF-14).
    _directores = tt != null ? [...tt.directorIds] : [if (yo.atiendeCitas) yo.id];
    _sinodales = [...?tt?.sinodalIds];
    _seguimiento = tt?.seguimientoId;
    final responsable = tt?.responsableId;
    _responsable = _alumnos.contains(responsable) ? responsable : _alumnos.firstOrNull;
  }

  @override
  void dispose() {
    _folio.dispose();
    _titulo.dispose();
    super.dispose();
  }

  void _marcarSucio() {
    if (!_sucio) setState(() => _sucio = true);
  }

  /// Profesores que aparecen en más de un rol (no permitido, RN-06).
  Set<String> get _repetidos {
    final vistos = <String>{};
    return {
      for (final id in [..._directores, ..._sinodales, ?_seguimiento])
        if (!vistos.add(id)) id,
    };
  }

  String? _validarRoles(Iterable<String> ids) => ids.any(_repetidos.contains)
      ? 'Un profesor no puede tener dos roles en el mismo TT.'
      : null;

  Future<void> _guardar(Usuario yo) async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) {
      Avisos.error(context, const AppException('Revisa los campos marcados en rojo.'));
      return;
    }
    final original = widget.tt;
    final tt = TrabajoTerminal(
      id: original?.id ?? 'TT${DateTime.now().microsecondsSinceEpoch}',
      folio: _folio.text.trim(),
      titulo: _titulo.text.trim(),
      etapa: _etapa,
      periodo: original?.periodo ?? HorarioAcademico.periodoActual,
      alumnoIds: [..._alumnos],
      directorIds: [..._directores],
      sinodalIds: [..._sinodales],
      seguimientoId: _seguimiento,
      responsableId: _responsable,
      creadoPor: original?.creadoPor ?? yo.id,
    );
    setState(() => _guardando = true);
    final ok = await Avisos.ejecutar(
      context,
      () => ref.read(ttViewModelProvider).guardar(tt),
      exito: _editando ? 'Cambios guardados' : 'TT ${tt.folio} registrado',
    );
    if (!mounted) return;
    setState(() => _guardando = false);
    if (ok) Navigator.pop(context, tt);
  }

  Future<void> _confirmarSalida() async {
    final salir = await Avisos.confirmar(
      context,
      titulo: '¿Descartar cambios?',
      mensaje: 'Los datos capturados en este TT no se guardarán.',
      confirmar: 'Descartar',
    );
    if (salir && mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final catalogo = ref.watch(catalogoProvider);
    final yo = ref.watch(usuarioActualProvider);
    return PopScope(
      canPop: !_sucio || _guardando,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmarSalida();
      },
      child: Scaffold(
        appBar: AppBar(title: Text(_editando ? 'Editar TT' : 'Nuevo TT')),
        body: AsyncVista<Catalogo>(
          valor: catalogo,
          reintentar: () => ref.invalidate(catalogoProvider),
          datos: (cat) => _formulario(cat, yo),
        ),
      ),
    );
  }

  Widget _formulario(Catalogo cat, Usuario yo) {
    final esCatt = yo.rol == Rol.catt;
    // Directores: cualquier profesor, incluidos los externos. Sinodales y
    // seguimiento: profesores de la escuela.
    final internos = cat.profesores.where((p) => p.rol == Rol.profesor).toList();
    String detalleProfesor(Usuario u) => u.rol == Rol.directorExterno
        ? ['Director externo', ?u.correo].join(' · ')
        : 'No. empleado ${u.identificador}';

    return Form(
      key: _formKey,
      autovalidateMode: AutovalidateMode.onUserInteraction,
      onChanged: _marcarSucio,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          if (!esCatt) ...[
            const _Nota(
              icono: Icons.info_outline,
              texto: 'Puedes dejar sinodales y profesor de seguimiento pendientes; '
                  'la CATT completará la integración. Debes participar en el TT con algún rol.',
            ),
            const SizedBox(height: 16),
          ],

          // ------------------------------------------------- datos generales
          TextFormField(
            controller: _folio,
            textCapitalization: TextCapitalization.characters,
            textInputAction: TextInputAction.next,
            decoration: const InputDecoration(
              labelText: 'Folio',
              hintText: 'p. ej. 2027-A001',
              prefixIcon: Icon(Icons.tag),
            ),
            validator: (v) {
              final folio = (v ?? '').trim();
              if (folio.isEmpty) return 'Ingresa el folio del TT';
              final duplicado = cat.trabajosTerminales
                  .any((t) => t.folio.toUpperCase() == folio.toUpperCase() && t.id != widget.tt?.id);
              return duplicado ? 'Ya existe un TT con ese folio' : null;
            },
          ),
          const SizedBox(height: 16),
          TextFormField(
            controller: _titulo,
            minLines: 1,
            maxLines: 3,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              labelText: 'Título',
              prefixIcon: Icon(Icons.title),
            ),
            validator: (v) => (v ?? '').trim().isEmpty ? 'Ingresa el título del TT' : null,
          ),
          const SizedBox(height: 16),
          Text('Etapa', style: context.textos.labelLarge),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: SegmentedButton<EtapaTT>(
              segments: [
                for (final e in EtapaTT.values)
                  ButtonSegment(value: e, label: Text(e.etiqueta), tooltip: 'Etapa ${e.etiqueta}'),
              ],
              selected: {_etapa},
              onSelectionChanged: (s) => setState(() {
                _etapa = s.first;
                _sucio = true;
              }),
            ),
          ),

          // ------------------------------------------------------- alumnos
          const SizedBox(height: 24),
          _CampoPersonas(
            etiqueta: 'Alumnos',
            ayuda: 'De 1 a 4 integrantes. Busca por nombre o boleta.',
            textoAgregar: 'Agregar alumno',
            seleccion: _alumnos,
            maximo: 4,
            catalogo: cat,
            candidatos: cat.alumnos,
            nombre: (u) => u.nombre,
            detalle: (u) => 'Boleta ${u.identificador}',
            validar: () {
              if (_alumnos.isEmpty) return 'Agrega al menos un alumno';
              if (_alumnos.length > 4) return 'Un TT tiene como máximo 4 alumnos';
              return null;
            },
            onChanged: (lista) => setState(() {
              _alumnos = lista;
              if (!_alumnos.contains(_responsable)) _responsable = _alumnos.firstOrNull;
            }),
          ),
          const SizedBox(height: 16),
          DropdownButtonFormField<String>(
            key: ValueKey('responsable-${_alumnos.join(',')}'),
            initialValue: _responsable,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'Alumno responsable',
              helperText: 'Agenda las citas del equipo con sus profesores.',
              prefixIcon: Icon(Icons.how_to_reg_outlined),
            ),
            disabledHint: const Text('Primero agrega alumnos'),
            items: [
              for (final id in _alumnos)
                DropdownMenuItem(
                  value: id,
                  child: Text(cat.usuario(id)?.nombre ?? cat.nombreDe(id), overflow: TextOverflow.ellipsis),
                ),
            ],
            onChanged: _alumnos.isEmpty ? null : (v) => setState(() => _responsable = v),
            validator: (v) => _alumnos.isNotEmpty && (v == null || !_alumnos.contains(v))
                ? 'Elige al alumno responsable'
                : null,
          ),

          // ---------------------------------------------------- profesores
          const SizedBox(height: 24),
          _CampoPersonas(
            etiqueta: 'Directores',
            ayuda: '1 o 2 directores; pueden ser externos.',
            textoAgregar: 'Agregar director',
            seleccion: _directores,
            maximo: 2,
            catalogo: cat,
            candidatos: cat.profesores
                .where((p) => !_sinodales.contains(p.id) && p.id != _seguimiento)
                .toList(),
            nombre: (u) => u.nombreMostrar,
            detalle: detalleProfesor,
            validar: () {
              if (_directores.isEmpty) return 'Agrega al menos un director';
              if (_directores.length > 2) return 'Un TT tiene 1 o 2 directores';
              final participa = esCatt ||
                  _directores.contains(yo.id) ||
                  _sinodales.contains(yo.id) ||
                  _seguimiento == yo.id;
              if (!participa) return 'Debes participar en el TT (por ejemplo, como director)';
              return _validarRoles(_directores);
            },
            onChanged: (lista) => setState(() => _directores = lista),
          ),
          const SizedBox(height: 16),
          _CampoPersonas(
            etiqueta: 'Sinodales',
            ayuda: esCatt
                ? 'Exactamente 3 sinodales.'
                : 'Hasta 3 sinodales; puedes dejarlos pendientes.',
            textoAgregar: 'Agregar sinodal',
            seleccion: _sinodales,
            maximo: 3,
            catalogo: cat,
            candidatos: internos
                .where((p) => !_directores.contains(p.id) && p.id != _seguimiento)
                .toList(),
            nombre: (u) => u.nombreMostrar,
            detalle: detalleProfesor,
            validar: () {
              if (_sinodales.length > 3) return 'Un TT tiene exactamente 3 sinodales';
              if (esCatt && _sinodales.length < 3) {
                final faltan = 3 - _sinodales.length;
                return faltan == 1 ? 'Falta 1 sinodal' : 'Faltan $faltan sinodales';
              }
              return _validarRoles(_sinodales);
            },
            onChanged: (lista) => setState(() => _sinodales = lista),
          ),
          const SizedBox(height: 16),
          _CampoPersonas(
            etiqueta: 'Profesor de seguimiento',
            ayuda: esCatt ? 'Un profesor de seguimiento.' : 'Opcional por ahora.',
            textoAgregar: 'Elegir profesor de seguimiento',
            seleccion: [?_seguimiento],
            maximo: 1,
            catalogo: cat,
            candidatos: internos
                .where((p) => !_directores.contains(p.id) && !_sinodales.contains(p.id))
                .toList(),
            nombre: (u) => u.nombreMostrar,
            detalle: detalleProfesor,
            validar: () {
              if (esCatt && _seguimiento == null) return 'Elige al profesor de seguimiento';
              return _validarRoles([?_seguimiento]);
            },
            onChanged: (lista) => setState(() => _seguimiento = lista.firstOrNull),
          ),

          // -------------------------------------------------------- guardar
          const SizedBox(height: 32),
          FilledButton.icon(
            onPressed: _guardando ? null : () => _guardar(yo),
            icon: _guardando
                ? const SizedBox.square(
                    dimension: 20,
                    child: CircularProgressIndicator(strokeWidth: 2.5),
                  )
                : const Icon(Icons.save_outlined),
            label: Text(_editando ? 'Guardar cambios' : 'Registrar TT'),
          ),
        ],
      ),
    );
  }
}

/// Campo de formulario para elegir de 1 a [maximo] personas mediante una
/// búsqueda; muestra el error de validación como cualquier otro campo.
class _CampoPersonas extends StatelessWidget {
  final String etiqueta;
  final String? ayuda;
  final String textoAgregar;
  final List<String> seleccion;
  final int maximo;
  final Catalogo catalogo;
  final List<Usuario> candidatos;
  final String Function(Usuario) nombre;
  final String Function(Usuario) detalle;
  final String? Function() validar;
  final ValueChanged<List<String>> onChanged;

  const _CampoPersonas({
    required this.etiqueta,
    required this.textoAgregar,
    required this.seleccion,
    required this.maximo,
    required this.catalogo,
    required this.candidatos,
    required this.nombre,
    required this.detalle,
    required this.validar,
    required this.onChanged,
    this.ayuda,
  });

  @override
  Widget build(BuildContext context) => FormField<List<String>>(
        initialValue: seleccion,
        validator: (_) => validar(),
        builder: (field) {
          void cambiar(List<String> nueva) {
            onChanged(nueva);
            field.didChange(nueva);
          }

          Future<void> agregar() async {
            final id = await _elegirPersona(
              context,
              titulo: textoAgregar,
              candidatos: candidatos.where((u) => !seleccion.contains(u.id)).toList(),
              nombre: nombre,
              detalle: detalle,
            );
            if (id != null) cambiar([...seleccion, id]);
          }

          return InputDecorator(
            isEmpty: false,
            decoration: InputDecoration(
              labelText: '$etiqueta (${seleccion.length}/$maximo)',
              helperText: ayuda,
              helperMaxLines: 2,
              errorText: field.errorText,
              errorMaxLines: 3,
              contentPadding: const EdgeInsets.fromLTRB(12, 16, 4, 8),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              for (final id in seleccion) _tile(context, id, () => cambiar([...seleccion]..remove(id))),
              if (seleccion.length < maximo)
                TextButton.icon(
                  onPressed: agregar,
                  icon: const Icon(Icons.person_add_alt),
                  label: Text(textoAgregar),
                ),
            ]),
          );
        },
      );

  Widget _tile(BuildContext context, String id, VoidCallback quitar) {
    final u = catalogo.usuario(id);
    final texto = u == null ? 'Usuario no registrado' : nombre(u);
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: u == null ? const CircleAvatar(child: Icon(Icons.person_outline)) : AvatarUsuario(usuario: u, radio: 20),
      title: Text(texto),
      subtitle: u == null ? null : Text(detalle(u)),
      trailing: IconButton(
        tooltip: 'Quitar a $texto',
        icon: const Icon(Icons.close),
        onPressed: quitar,
      ),
    );
  }
}

/// Hoja inferior con búsqueda por nombre, boleta, número de empleado o correo.
Future<String?> _elegirPersona(
  BuildContext context, {
  required String titulo,
  required List<Usuario> candidatos,
  required String Function(Usuario) nombre,
  required String Function(Usuario) detalle,
}) =>
    showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => _SelectorPersona(
        titulo: titulo,
        candidatos: candidatos,
        nombre: nombre,
        detalle: detalle,
      ),
    );

class _SelectorPersona extends StatefulWidget {
  final String titulo;
  final List<Usuario> candidatos;
  final String Function(Usuario) nombre;
  final String Function(Usuario) detalle;

  const _SelectorPersona({
    required this.titulo,
    required this.candidatos,
    required this.nombre,
    required this.detalle,
  });

  @override
  State<_SelectorPersona> createState() => _SelectorPersonaState();
}

class _SelectorPersonaState extends State<_SelectorPersona> {
  String _consulta = '';

  @override
  Widget build(BuildContext context) {
    final lista = widget.candidatos.where((u) => usuarioCoincide(u, _consulta)).toList()
      ..sort((a, b) => a.nombre.compareTo(b.nombre));
    return FractionallySizedBox(
      heightFactor: .85,
      child: Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Semantics(
              header: true,
              child: Text(widget.titulo, style: context.textos.titleLarge),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: TextField(
              autofocus: true,
              textInputAction: TextInputAction.search,
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                hintText: 'Nombre, boleta, número de empleado o correo',
              ),
              onChanged: (v) => setState(() => _consulta = v),
            ),
          ),
          Expanded(
            child: lista.isEmpty
                ? const VistaVacia(
                    icono: Icons.person_search_outlined,
                    titulo: 'Sin coincidencias',
                    mensaje: 'Revisa la búsqueda. Las personas que ya tienen un rol en este TT no aparecen.',
                  )
                : ListView.builder(
                    itemCount: lista.length,
                    itemBuilder: (_, i) {
                      final u = lista[i];
                      return ListTile(
                        leading: AvatarUsuario(usuario: u),
                        title: Text(widget.nombre(u)),
                        subtitle: Text(widget.detalle(u)),
                        onTap: () => Navigator.pop(context, u.id),
                      );
                    },
                  ),
          ),
        ]),
      ),
    );
  }
}

/// Nota informativa con icono.
class _Nota extends StatelessWidget {
  final IconData icono;
  final String texto;
  const _Nota({required this.icono, required this.texto});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: context.colors.secondaryContainer.withValues(alpha: .5),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icono, color: context.colors.onSecondaryContainer),
          const SizedBox(width: 12),
          Expanded(child: Text(texto, style: context.textos.bodyMedium)),
        ]),
      );
}
