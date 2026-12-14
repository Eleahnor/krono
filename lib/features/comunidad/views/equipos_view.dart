import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/comunes.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/vistas_estado.dart';
import '../../../data/providers.dart';
import '../../../domain/models/academico.dart';
import '../../../domain/models/catalogo.dart';
import '../../../domain/models/social.dart';
import '../../../domain/models/usuario.dart';
import '../../auth/viewmodels/sesion_viewmodel.dart';
import '../../citas/views/solicitar_cita_view.dart';
import '../viewmodels/comunidad_viewmodel.dart';

/// Equipos de clase del alumno (RF-26, citas de equipo de RF-18).
///
/// Muestra cada equipo con su materia, líder e integrantes. Cualquier alumno
/// puede crear un equipo con compañeros de su mismo grupo; solo el líder puede
/// agendar citas para el equipo o eliminarlo (con confirmación, RF-27).
class EquiposView extends ConsumerWidget {
  const EquiposView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final yo = ref.watch(usuarioActualProvider);
    final valor = ref.watch(catalogoProvider);

    if (!yo.esAlumno) {
      return Scaffold(
        appBar: AppBar(title: const Text('Equipos de clase')),
        body: const VistaVacia(
          icono: Icons.groups_outlined,
          titulo: 'Función para alumnos',
          mensaje: 'Los equipos de clase los forman los alumnos de un mismo grupo.',
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Equipos de clase')),
      floatingActionButton: valor.hasValue
          ? FloatingActionButton.extended(
              heroTag: null, // varias pestañas del shell tienen FAB a la vez
              onPressed: () => _nuevoEquipo(context),
              icon: const Icon(Icons.group_add_outlined),
              label: const Text('Nuevo equipo'),
            )
          : null,
      body: AsyncVista<Catalogo>(
        valor: valor,
        reintentar: () => ref.invalidate(catalogoProvider),
        datos: (cat) {
          final equipos = cat.equiposDe(yo.id)
            ..sort((a, b) {
              final m = (cat.materia(a.materiaId)?.nombre ?? '').compareTo(
                cat.materia(b.materiaId)?.nombre ?? '',
              );
              return m != 0 ? m : a.nombre.compareTo(b.nombre);
            });
          if (equipos.isEmpty) {
            return VistaVacia(
              icono: Icons.groups_outlined,
              titulo: 'Aún no tienes equipos',
              mensaje:
                  'Crea un equipo con compañeros de tu mismo grupo para agendar '
                  'asesorías juntos.',
              accion: FilledButton.tonalIcon(
                onPressed: () => _nuevoEquipo(context),
                icon: const Icon(Icons.group_add_outlined),
                label: const Text('Nuevo equipo'),
              ),
            );
          }
          return ListView(
            padding: const EdgeInsets.only(top: 8, bottom: 96),
            children: [for (final e in equipos) _EquipoCard(equipo: e, catalogo: cat, yo: yo)],
          );
        },
      ),
    );
  }

  void _nuevoEquipo(BuildContext context) => Navigator.push(
    context,
    MaterialPageRoute(fullscreenDialog: true, builder: (_) => const _NuevoEquipoView()),
  );
}

/// Tarjeta de un equipo con sus integrantes y acciones del líder.
class _EquipoCard extends ConsumerWidget {
  final Equipo equipo;
  final Catalogo catalogo;
  final Usuario yo;

  const _EquipoCard({required this.equipo, required this.catalogo, required this.yo});

  Future<void> _eliminar(BuildContext context, WidgetRef ref) async {
    final ok = await Avisos.confirmar(
      context,
      titulo: 'Eliminar equipo',
      mensaje:
          'Se eliminará el equipo "${equipo.nombre}" para todos sus integrantes. '
          'Esta acción no se puede deshacer.',
      confirmar: 'Eliminar',
    );
    if (!ok || !context.mounted) return;
    await Avisos.ejecutar(
      context,
      () => ref.read(comunidadViewModelProvider).eliminarEquipo(equipo),
      exito: 'Equipo eliminado.',
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cat = catalogo;
    final materia = cat.materia(equipo.materiaId);
    final nombreMateria = materia?.nombre ?? 'Materia no disponible';
    final grupo = cat.gruposCompartidos(equipo.integranteIds, equipo.materiaId).firstOrNull;
    final soyLider = equipo.liderId == yo.id;
    final lider = cat.usuario(equipo.liderId);

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  backgroundColor: context.palette.colorDeMateria(nombreMateria),
                  foregroundColor: context.palette.sobreMateria,
                  child: const Icon(Icons.groups),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Semantics(
                        header: true,
                        child: Text(equipo.nombre, style: context.textos.titleMedium),
                      ),
                      Text(
                        grupo == null ? nombreMateria : '$nombreMateria · Grupo ${grupo.clave}',
                        style: context.textos.bodyMedium?.copyWith(
                          color: context.colors.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                if (soyLider)
                  IconButton(
                    tooltip: 'Eliminar equipo ${equipo.nombre}',
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () => _eliminar(context, ref),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Icon(Icons.workspace_premium_outlined, size: 18, color: context.colors.primary),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Líder: ${lider?.nombreMostrar ?? 'Usuario'}${soyLider ? ' (tú)' : ''}',
                    style: context.textos.bodyMedium,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text('Integrantes (${equipo.integranteIds.length})', style: context.textos.labelLarge),
            const SizedBox(height: 4),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final id in equipo.integranteIds)
                  _IntegranteChip(
                    usuario: cat.usuario(id),
                    esYo: id == yo.id,
                    esLider: id == equipo.liderId,
                  ),
              ],
            ),
            const SizedBox(height: 8),
            if (soyLider)
              Align(
                alignment: Alignment.centerRight,
                child: Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: FilledButton.tonalIcon(
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => SolicitarCitaView(equipoId: equipo.id)),
                    ),
                    icon: const Icon(Icons.event_available_outlined),
                    label: const Text('Agendar cita del equipo'),
                  ),
                ),
              )
            else
              Row(
                children: [
                  Icon(Icons.info_outline, size: 16, color: context.colors.onSurfaceVariant),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Solo el líder puede agendar citas del equipo o eliminarlo.',
                      style: context.textos.bodySmall?.copyWith(
                        color: context.colors.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

/// Chip de un integrante; el líder se marca con icono y texto.
class _IntegranteChip extends StatelessWidget {
  final Usuario? usuario;
  final bool esYo;
  final bool esLider;

  const _IntegranteChip({required this.usuario, required this.esYo, required this.esLider});

  @override
  Widget build(BuildContext context) {
    final u = usuario;
    final nombre = '${u?.nombreMostrar ?? 'Usuario'}${esYo ? ' (tú)' : ''}';
    return Chip(
      visualDensity: VisualDensity.compact,
      avatar: u == null ? const Icon(Icons.person_outline) : AvatarUsuario(usuario: u, radio: 12),
      label: Text(esLider ? '$nombre · líder' : nombre),
    );
  }
}

/// Diálogo de pantalla completa para crear un equipo (RF-26).
///
/// La materia se limita a las que cursa el alumno; los integrantes se eligen
/// entre compañeros inscritos en su mismo grupo (marcando a sus amigos) o se
/// agregan por código personal.
class _NuevoEquipoView extends ConsumerStatefulWidget {
  const _NuevoEquipoView();

  @override
  ConsumerState<_NuevoEquipoView> createState() => _NuevoEquipoViewState();
}

class _NuevoEquipoViewState extends ConsumerState<_NuevoEquipoView> {
  final _nombreCtrl = TextEditingController();
  final _codigoCtrl = TextEditingController();
  final _filtroCtrl = TextEditingController();

  String? _materiaId;
  final Set<String> _seleccion = {};
  final Set<String> _porCodigo = {};
  bool _guardando = false;

  @override
  void initState() {
    super.initState();
    _filtroCtrl.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _nombreCtrl.dispose();
    _codigoCtrl.dispose();
    _filtroCtrl.dispose();
    super.dispose();
  }

  /// Materias (sin repetir) de los grupos en los que está inscrito el alumno.
  List<Materia> _materias(Catalogo cat, Usuario yo) {
    final ids = <String>{};
    final resultado = <Materia>[];
    for (final g in cat.gruposDeAlumno(yo.id)) {
      final m = cat.materia(g.materiaId);
      if (m != null && ids.add(m.id)) resultado.add(m);
    }
    return resultado..sort((a, b) => a.nombre.compareTo(b.nombre));
  }

  /// Compañeros inscritos en los grupos de la materia elegida, con la clave
  /// del grupo que comparten.
  Map<String, Grupo> _companeros(Catalogo cat, Usuario yo) {
    final mapa = <String, Grupo>{};
    if (_materiaId == null) return mapa;
    for (final g in cat.gruposDeAlumno(yo.id).where((g) => g.materiaId == _materiaId)) {
      for (final id in cat.alumnosDeGrupo(g.id)) {
        if (id != yo.id) mapa.putIfAbsent(id, () => g);
      }
    }
    return mapa;
  }

  void _elegirMateria(String? id) => setState(() {
    _materiaId = id;
    _seleccion.clear();
    _porCodigo.clear();
  });

  void _agregarPorCodigo(Catalogo cat, Usuario yo, Map<String, Grupo> companeros) {
    final codigo = _codigoCtrl.text.trim().toUpperCase().replaceFirst('ESCOMEET:AMIGO:', '');
    if (codigo.isEmpty) {
      Avisos.info(context, 'Escribe el código personal de tu compañero.');
      return;
    }
    final u = cat.usuarioPorCodigo(codigo);
    if (u == null) {
      Avisos.error(context, const AppException('No encontramos a ningún alumno con ese código.'));
      return;
    }
    if (u.id == yo.id) {
      Avisos.info(context, 'Ya formas parte del equipo como líder.');
      return;
    }
    if (!companeros.containsKey(u.id)) {
      final materia = cat.materia(_materiaId)?.nombre ?? 'esta materia';
      Avisos.error(
        context,
        AppException('${u.nombreMostrar} no está inscrito en tu grupo de $materia.'),
      );
      return;
    }
    setState(() {
      _porCodigo.add(u.id);
      _seleccion.add(u.id);
    });
    _codigoCtrl.clear();
    Avisos.exito(context, '${u.nombreMostrar} se agregó al equipo.');
  }

  Future<void> _crear() async {
    final materiaId = _materiaId;
    if (materiaId == null) {
      Avisos.info(context, 'Elige la materia del equipo.');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() => _guardando = true);
    final ok = await Avisos.ejecutar(
      context,
      () => ref
          .read(comunidadViewModelProvider)
          .crearEquipo(
            nombre: _nombreCtrl.text,
            materiaId: materiaId,
            integranteIds: _seleccion.toList(),
          ),
      exito: 'Equipo "${_nombreCtrl.text.trim()}" creado.',
    );
    if (!mounted) return;
    setState(() => _guardando = false);
    if (ok) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final yo = ref.watch(usuarioActualProvider);
    final valor = ref.watch(catalogoProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Nuevo equipo'),
        actions: [
          TextButton(
            onPressed: _guardando || valor.value == null ? null : _crear,
            child: const Text('Crear'),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: AsyncVista<Catalogo>(
        valor: valor,
        reintentar: () => ref.invalidate(catalogoProvider),
        datos: (cat) {
          final materias = _materias(cat, yo);
          if (materias.isEmpty) {
            return const VistaVacia(
              icono: Icons.menu_book_outlined,
              titulo: 'Sin materias registradas',
              mensaje:
                  'Inscríbete a tus grupos en Horario para poder formar equipos '
                  'con tus compañeros.',
            );
          }
          if (_materiaId == null && materias.length == 1) _materiaId = materias.first.id;
          return _formulario(context, cat, yo, materias);
        },
      ),
    );
  }

  Widget _formulario(BuildContext context, Catalogo cat, Usuario yo, List<Materia> materias) {
    final companeros = _companeros(cat, yo);
    final amigos = cat.amigosDe(yo.id).toSet();
    final filtro = _filtroCtrl.text.trim().toLowerCase();

    // Candidatos: compañeros del grupo, amigos y los agregados por código.
    final candidatos =
        <Usuario>[
              for (final id in {
                ...companeros.keys,
                if (_materiaId != null) ...amigos,
                ..._porCodigo,
              })
                ?cat.usuario(id),
            ]
            .where(
              (u) =>
                  filtro.isEmpty ||
                  u.nombreMostrar.toLowerCase().contains(filtro) ||
                  u.nombre.toLowerCase().contains(filtro),
            )
            .toList()
          ..sort((a, b) {
            int peso(Usuario u) =>
                (companeros.containsKey(u.id) ? 0 : 2) + (amigos.contains(u.id) ? 0 : 1);
            final p = peso(a).compareTo(peso(b));
            return p != 0 ? p : a.nombreMostrar.compareTo(b.nombreMostrar);
          });

    return ListView(
      padding: const EdgeInsets.fromLTRB(0, 8, 0, 32),
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: TextField(
            controller: _nombreCtrl,
            enabled: !_guardando,
            maxLength: 40,
            textCapitalization: TextCapitalization.sentences,
            textInputAction: TextInputAction.next,
            decoration: const InputDecoration(
              labelText: 'Nombre del equipo',
              prefixIcon: Icon(Icons.badge_outlined),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: DropdownMenu<String>(
            expandedInsets: EdgeInsets.zero,
            enabled: !_guardando,
            initialSelection: _materiaId,
            label: const Text('Materia'),
            leadingIcon: const Icon(Icons.menu_book_outlined),
            helperText: 'Solo aparecen las materias que cursas.',
            onSelected: _elegirMateria,
            dropdownMenuEntries: [
              for (final m in materias) DropdownMenuEntry(value: m.id, label: m.nombre),
            ],
          ),
        ),
        TituloSeccion('Integrantes (${_seleccion.length + 1})'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Text(
            'Tú serás el líder. Todos deben cursar la materia en tu mismo grupo.',
            style: context.textos.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
          ),
        ),
        if (_materiaId == null)
          const VistaVacia(
            icono: Icons.touch_app_outlined,
            titulo: 'Elige una materia',
            mensaje: 'Después podrás seleccionar a tus compañeros de grupo.',
          )
        else ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: TextField(
                    controller: _codigoCtrl,
                    enabled: !_guardando,
                    autocorrect: false,
                    maxLength: 12,
                    textCapitalization: TextCapitalization.characters,
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => _agregarPorCodigo(cat, yo, companeros),
                    decoration: const InputDecoration(
                      labelText: 'Agregar por código',
                      hintText: 'Ej. K0A1B2',
                      prefixIcon: Icon(Icons.pin_outlined),
                      counterText: '',
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: IconButton.filledTonal(
                    tooltip: 'Agregar compañero por código',
                    onPressed: _guardando ? null : () => _agregarPorCodigo(cat, yo, companeros),
                    icon: const Icon(Icons.person_add_alt_1_outlined),
                  ),
                ),
              ],
            ),
          ),
          if (companeros.length + amigos.length > 8)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: TextField(
                controller: _filtroCtrl,
                decoration: InputDecoration(
                  labelText: 'Buscar compañero',
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: _filtroCtrl.text.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Borrar búsqueda',
                          icon: const Icon(Icons.clear),
                          onPressed: _filtroCtrl.clear,
                        ),
                ),
              ),
            ),
          const SizedBox(height: 8),
          if (candidatos.isEmpty)
            VistaVacia(
              icono: Icons.person_search_outlined,
              titulo: filtro.isEmpty ? 'No hay compañeros en tu grupo' : 'Sin coincidencias',
              mensaje: filtro.isEmpty
                  ? 'Cuando tus compañeros se inscriban a tu grupo aparecerán aquí. '
                        'También puedes agregarlos por código.'
                  : 'Prueba con otro nombre.',
            )
          else
            for (final u in candidatos)
              _CandidatoTile(
                usuario: u,
                grupo: companeros[u.id],
                esAmigo: amigos.contains(u.id),
                seleccionado: _seleccion.contains(u.id),
                onChanged: _guardando || !companeros.containsKey(u.id)
                    ? null
                    : (v) => setState(() {
                        if (v) {
                          _seleccion.add(u.id);
                        } else {
                          _seleccion.remove(u.id);
                        }
                      }),
              ),
        ],
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
          child: FilledButton.icon(
            onPressed: _guardando ? null : _crear,
            icon: _guardando
                ? const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.check),
            label: Text(_guardando ? 'Creando…' : 'Crear equipo'),
          ),
        ),
      ],
    );
  }
}

/// Compañero seleccionable; si no comparte grupo se muestra deshabilitado
/// con el motivo en texto.
class _CandidatoTile extends StatelessWidget {
  final Usuario usuario;
  final Grupo? grupo;
  final bool esAmigo;
  final bool seleccionado;
  final ValueChanged<bool>? onChanged;

  const _CandidatoTile({
    required this.usuario,
    required this.grupo,
    required this.esAmigo,
    required this.seleccionado,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final g = grupo;
    final detalle = g == null
        ? 'No cursa esta materia en tu grupo'
        : [if (esAmigo) 'Amigo', 'Grupo ${g.clave}'].join(' · ');
    return CheckboxListTile(
      value: seleccionado,
      onChanged: onChanged == null ? null : (v) => onChanged!(v ?? false),
      secondary: AvatarUsuario(usuario: usuario),
      title: Text(usuario.nombreMostrar),
      subtitle: Row(
        children: [
          Icon(
            g == null ? Icons.block : (esAmigo ? Icons.favorite_border : Icons.school_outlined),
            size: 14,
          ),
          const SizedBox(width: 4),
          Expanded(child: Text(detalle)),
        ],
      ),
    );
  }
}
