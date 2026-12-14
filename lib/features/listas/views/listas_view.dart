import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/validadores.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/vistas_estado.dart';
import '../../../domain/models/academico.dart';
import '../viewmodels/listas_viewmodel.dart';
import 'lista_import_view.dart';

/// Grupos del profesor con su lista de alumnos (RF-09).
class ListasView extends ConsumerWidget {
  const ListasView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final listas = ref.watch(misListasProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Listas de grupo')),
      body: AsyncVista(
        valor: listas,
        reintentar: () => ref.invalidate(misListasProvider),
        datos: (grupos) => grupos.isEmpty
            ? const VistaVacia(
                icono: Icons.groups_outlined,
                titulo: 'Aún no tienes grupos',
                mensaje: 'Agrega tus clases en Horario y después carga la lista de cada grupo.',
              )
            : ListView(
                padding: const EdgeInsets.only(bottom: 24),
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                    child: Text(
                      'Sube la lista del SAES (PDF, Excel o CSV) o captúrala a mano. Los alumnos '
                      'de la lista aparecen como "de clase" al pedirte cita, aunque no hayan '
                      'capturado su horario.',
                      style: context.textos.bodyMedium?.copyWith(color: context.colors.onSurfaceVariant),
                    ),
                  ),
                  for (final r in grupos)
                    Card(
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: context.colors.secondaryContainer,
                          foregroundColor: context.colors.onSecondaryContainer,
                          child: const Icon(Icons.groups_outlined),
                        ),
                        title: Text(r.materia?.nombre ?? 'Materia'),
                        subtitle: Text(
                          'Grupo ${r.grupo.clave} · ${r.grupo.periodo}\n'
                          '${r.enLista == 0 ? 'Sin lista' : '${r.enLista} en la lista · ${r.conCuenta} con cuenta'}',
                        ),
                        isThreeLine: true,
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => ListaGrupoView(grupo: r.grupo, materia: r.materia)),
                        ),
                      ),
                    ),
                ],
              ),
      ),
    );
  }
}

/// Lista de un grupo: alta manual, importación, edición y baja.
class ListaGrupoView extends ConsumerWidget {
  final Grupo grupo;
  final Materia? materia;

  const ListaGrupoView({super.key, required this.grupo, this.materia});

  Future<void> _importar(BuildContext context) => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => ListaImportView(grupo: grupo, materia: materia)),
      );

  Future<void> _capturar(BuildContext context, WidgetRef ref, {AlumnoLista? editar}) async {
    final datos = await showDialog<({String boleta, String nombre})>(
      context: context,
      builder: (_) => DialogoAlumnoLista(inicial: editar),
    );
    if (datos == null || !context.mounted) return;
    final vm = ref.read(listasViewModelProvider);
    await Avisos.ejecutar(
      context,
      () => editar == null
          ? vm.agregar(grupo, boleta: datos.boleta, nombre: datos.nombre)
          : vm.editar(grupo, editar, boleta: datos.boleta, nombre: datos.nombre),
      exito: editar == null ? 'Alumno agregado' : 'Cambios guardados',
    );
  }

  Future<void> _eliminar(BuildContext context, WidgetRef ref, AlumnoLista a) async {
    final ok = await Avisos.confirmar(
      context,
      titulo: '¿Quitar a ${a.nombre}?',
      mensaje: 'Dejará de aparecer en la lista del grupo ${grupo.clave}.',
      confirmar: 'Quitar',
    );
    if (!ok || !context.mounted) return;
    await Avisos.ejecutar(context, () => ref.read(listasViewModelProvider).eliminar(grupo, a), exito: 'Alumno quitado');
  }

  Future<void> _vaciar(BuildContext context, WidgetRef ref) async {
    final ok = await Avisos.confirmar(
      context,
      titulo: '¿Vaciar la lista?',
      mensaje: 'Se quitarán todos los alumnos de la lista del grupo ${grupo.clave}.',
      confirmar: 'Vaciar',
    );
    if (!ok || !context.mounted) return;
    await Avisos.ejecutar(context, () => ref.read(listasViewModelProvider).vaciar(grupo), exito: 'Lista vaciada');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lista = ref.watch(listaDeGrupoProvider(grupo.id));
    final hayAlumnos = lista.value?.isNotEmpty ?? false;
    return Scaffold(
      appBar: AppBar(
        title: Text('Lista ${grupo.clave}'),
        actions: [
          IconButton(
            tooltip: 'Importar lista (PDF, Excel o CSV)',
            icon: const Icon(Icons.upload_file),
            onPressed: () => _importar(context),
          ),
          if (hayAlumnos)
            PopupMenuButton<void>(
              tooltip: 'Más opciones',
              itemBuilder: (_) => [
                PopupMenuItem(
                  onTap: () => _vaciar(context, ref),
                  child: const ListTile(leading: Icon(Icons.delete_sweep_outlined), title: Text('Vaciar lista')),
                ),
              ],
            ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: null, // varias pestañas del shell tienen FAB a la vez
        onPressed: () => _capturar(context, ref),
        icon: const Icon(Icons.person_add_alt_1),
        label: const Text('Agregar alumno'),
      ),
      body: AsyncVista(
        valor: lista,
        reintentar: () => ref.invalidate(listaDeGrupoProvider(grupo.id)),
        datos: (alumnos) {
          if (alumnos.isEmpty) {
            return VistaVacia(
              icono: Icons.list_alt_outlined,
              titulo: 'La lista está vacía',
              mensaje: 'Sube el PDF del SAES, un Excel o un CSV, o agrega a tus alumnos uno por uno.',
              accion: FilledButton.icon(
                onPressed: () => _importar(context),
                icon: const Icon(Icons.upload_file),
                label: const Text('Importar lista'),
              ),
            );
          }
          final conCuenta = alumnos.where((a) => a.cuenta != null).length;
          return ListView(
            padding: const EdgeInsets.only(bottom: 96),
            children: [
              ListTile(
                title: Text(materia?.nombre ?? 'Grupo ${grupo.clave}', style: context.textos.titleMedium),
                subtitle: Text('${alumnos.length} alumno(s) · $conCuenta con cuenta en ESCOMeet'),
              ),
              for (final a in alumnos) _FilaAlumno(
                vista: a,
                onEditar: () => _capturar(context, ref, editar: a.alumno),
                onEliminar: () => _eliminar(context, ref, a.alumno),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _FilaAlumno extends StatelessWidget {
  final AlumnoListaVista vista;
  final VoidCallback onEditar;
  final VoidCallback onEliminar;

  const _FilaAlumno({required this.vista, required this.onEditar, required this.onEliminar});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final a = vista.alumno;
    final (icono, color, estado) = vista.cuenta == null
        ? (Icons.person_off_outlined, context.colors.onSurfaceVariant, 'Sin cuenta')
        : vista.enHorario
            ? (Icons.event_available, p.exito, 'Con cuenta · tiene el grupo en su horario')
            : (Icons.verified_user_outlined, p.info, 'Con cuenta');
    return ListTile(
      leading: CircleAvatar(
        backgroundColor: context.colors.surfaceContainerHighest,
        foregroundColor: context.colors.onSurface,
        child: Text(a.nombre.isEmpty ? '?' : a.nombre[0].toUpperCase()),
      ),
      title: Text(a.nombre),
      subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(a.boleta),
        Semantics(
          label: 'Estado: $estado',
          excludeSemantics: true,
          child: Row(children: [
            Icon(icono, size: 16, color: color),
            const SizedBox(width: 4),
            Flexible(child: Text(estado, style: context.textos.labelMedium?.copyWith(color: color))),
          ]),
        ),
      ]),
      isThreeLine: true,
      trailing: PopupMenuButton<void>(
        tooltip: 'Opciones de ${a.nombre}',
        itemBuilder: (_) => [
          PopupMenuItem(onTap: onEditar, child: const ListTile(leading: Icon(Icons.edit_outlined), title: Text('Editar'))),
          PopupMenuItem(
            onTap: onEliminar,
            child: const ListTile(leading: Icon(Icons.person_remove_outlined), title: Text('Quitar de la lista')),
          ),
        ],
      ),
    );
  }
}

/// Captura o corrección manual de un alumno (boleta y nombre).
class DialogoAlumnoLista extends StatefulWidget {
  final AlumnoLista? inicial;
  final String? boleta;
  final String? nombre;
  final String titulo;

  const DialogoAlumnoLista({super.key, this.inicial, this.boleta, this.nombre, this.titulo = ''});

  @override
  State<DialogoAlumnoLista> createState() => _DialogoAlumnoListaState();
}

class _DialogoAlumnoListaState extends State<DialogoAlumnoLista> {
  final _formKey = GlobalKey<FormState>();
  late final _boleta = TextEditingController(text: widget.inicial?.boleta ?? widget.boleta ?? '');
  late final _nombre = TextEditingController(text: widget.inicial?.nombre ?? widget.nombre ?? '');

  @override
  void dispose() {
    _boleta.dispose();
    _nombre.dispose();
    super.dispose();
  }

  void _aceptar() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.pop(context, (boleta: _boleta.text.trim().toUpperCase(), nombre: _nombre.text.trim()));
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(widget.titulo.isNotEmpty
            ? widget.titulo
            : widget.inicial == null
                ? 'Agregar alumno'
                : 'Editar alumno'),
        scrollable: true,
        content: Form(
          key: _formKey,
          autovalidateMode: AutovalidateMode.onUserInteraction,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextFormField(
              controller: _boleta,
              autofocus: widget.inicial == null,
              maxLength: 10,
              textCapitalization: TextCapitalization.characters,
              decoration: const InputDecoration(labelText: 'Boleta', prefixIcon: Icon(Icons.badge_outlined)),
              validator: Validadores.boleta,
            ),
            TextFormField(
              controller: _nombre,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(labelText: 'Nombre completo', prefixIcon: Icon(Icons.person_outline)),
              validator: (v) => Validadores.requerido(v, 'El nombre'),
              onFieldSubmitted: (_) => _aceptar(),
            ),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
          FilledButton(onPressed: _aceptar, child: const Text('Guardar')),
        ],
      );
}
