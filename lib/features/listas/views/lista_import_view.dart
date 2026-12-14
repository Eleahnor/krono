import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/vistas_estado.dart';
import '../../../data/importacion/lector_archivos.dart';
import '../../../data/providers.dart';
import '../../../domain/models/academico.dart';
import '../../../domain/models/catalogo.dart';
import '../../../domain/rules/reglas_lista_grupo.dart';
import '../viewmodels/listas_viewmodel.dart';
import 'listas_view.dart';

/// Importación de la lista de un grupo desde PDF, Excel o CSV (RF-09).
///
/// Nada se guarda hasta que el profesor revisa la vista previa: puede
/// corregir, desmarcar o agregar renglones (RNF-13).
class ListaImportView extends ConsumerStatefulWidget {
  final Grupo grupo;
  final Materia? materia;

  const ListaImportView({super.key, required this.grupo, this.materia});

  @override
  ConsumerState<ListaImportView> createState() => _ListaImportViewState();
}

class _ListaImportViewState extends ConsumerState<ListaImportView> {
  List<FilaListaGrupo>? _filas;
  String? _origen;
  bool _leyendo = false;
  bool _guardando = false;

  Grupo get _grupo => widget.grupo;

  Future<void> _elegirArchivo() async {
    setState(() => _leyendo = true);
    try {
      final archivo = await FilePicker.pickFile(
        dialogTitle: 'Elige la lista del grupo ${_grupo.clave}',
        type: FileType.custom,
        allowedExtensions: LectorArchivos.extensionesLista,
      );
      if (archivo == null) return;
      final filas = await ref.read(listasViewModelProvider).leerArchivo(await archivo.readAsBytes(), archivo.name);
      if (mounted) {
        setState(() {
          _filas = filas;
          _origen = archivo.name;
        });
      }
    } on AppException catch (e) {
      if (mounted) Avisos.error(context, e);
    } catch (_) {
      if (mounted) Avisos.error(context, const AppException('No se pudo abrir el archivo.'));
    } finally {
      if (mounted) setState(() => _leyendo = false);
    }
  }

  Future<void> _pegar() async {
    final texto = await Avisos.pedirTexto(
      context,
      titulo: 'Pegar lista',
      etiqueta: 'Celdas de Excel o un alumno por renglón (boleta y nombre)',
      confirmar: 'Revisar',
    );
    if (texto == null || texto.trim().isEmpty || !mounted) return;
    try {
      final filas = ref.read(listasViewModelProvider).leerTexto(texto);
      setState(() {
        _filas = filas;
        _origen = 'Texto pegado';
      });
    } on AppException catch (e) {
      Avisos.error(context, e);
    }
  }

  Future<void> _editar(FilaListaGrupo f) async {
    final datos = await showDialog<({String boleta, String nombre})>(
      context: context,
      builder: (_) => DialogoAlumnoLista(
        boleta: f.boleta,
        nombre: f.nombre,
        titulo: f.linea == 0 ? 'Agregar alumno' : 'Corregir línea ${f.linea}',
      ),
    );
    if (datos == null) return;
    setState(() {
      f
        ..boleta = datos.boleta
        ..nombre = datos.nombre
        ..grupo = ''
        ..incluir = true;
    });
  }

  Future<void> _agregarFila() async {
    final f = FilaListaGrupo(linea: 0);
    await _editar(f);
    if (f.boleta.isNotEmpty && mounted) setState(() => _filas!.add(f));
  }

  Future<void> _guardar(int n) async {
    setState(() => _guardando = true);
    final ok = await Avisos.ejecutar(
      context,
      () => ref.read(listasViewModelProvider).guardar(_grupo, _filas!),
      exito: n == 1 ? 'Se guardó 1 alumno' : 'Se guardaron $n alumnos',
    );
    if (!mounted) return;
    setState(() => _guardando = false);
    if (ok) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final filas = _filas;
    final catalogo = ref.watch(catalogoProvider);
    return PopScope(
      canPop: filas == null || _guardando,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final salir = await Avisos.confirmar(
          context,
          titulo: '¿Salir sin guardar?',
          mensaje: 'Se perderá la vista previa y sus correcciones.',
          confirmar: 'Salir',
        );
        if (salir && context.mounted) Navigator.pop(context);
      },
      child: Scaffold(
        appBar: AppBar(title: Text(filas == null ? 'Importar lista ${_grupo.clave}' : 'Vista previa')),
        body: filas == null
            ? _inicio()
            : AsyncVista<Catalogo>(
                valor: catalogo,
                datos: (cat) => _vistaPrevia(filas, cat),
              ),
        bottomNavigationBar: filas == null ? null : _barraGuardar(filas),
      ),
    );
  }

  Widget _inicio() => ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          Text(
            '${widget.materia?.nombre ?? 'Grupo'} · ${_grupo.clave}',
            style: context.textos.titleMedium,
          ),
          const SizedBox(height: 8),
          Text(
            'Sube la lista que descargas del SAES o una que tengas en Excel. Buscamos en '
            'cada renglón la boleta y el nombre; antes de guardar podrás revisarlos.',
            style: context.textos.bodyLarge,
          ),
          const SizedBox(height: 16),
          Card(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Semantics(header: true, child: Text('Formatos', style: context.textos.titleSmall)),
                const SizedBox(height: 8),
                const _Punto(Icons.picture_as_pdf_outlined, 'PDF con texto (no escaneado): un alumno por renglón.'),
                const _Punto(Icons.table_chart_outlined,
                    'Excel (.xlsx) o CSV con columnas "boleta" y "nombre" (o apellidos y nombre). '
                    'La columna "grupo" o "secuencia" es opcional.'),
                const _Punto(Icons.content_paste, 'También puedes copiar las celdas en Excel y pegarlas.'),
              ]),
            ),
          ),
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: _leyendo ? null : _elegirArchivo,
            icon: _leyendo
                ? const SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2.5))
                : const Icon(Icons.upload_file),
            label: const Text('Elegir PDF, Excel o CSV'),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: _leyendo ? null : _pegar,
            icon: const Icon(Icons.content_paste),
            label: const Text('Pegar lista'),
          ),
        ],
      );

  Widget _vistaPrevia(List<FilaListaGrupo> filas, Catalogo cat) {
    final revision = ReglasListaGrupo.revisar(filas, claveGrupo: _grupo.clave);
    final validas = filas.where((f) => f.incluir && revision[f]!.isEmpty).length;
    final conErrores = filas.where((f) => revision[f]!.isNotEmpty).length;
    return ListView(
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        ListTile(
          leading: const Icon(Icons.description_outlined),
          title: Text(_origen ?? 'Archivo', overflow: TextOverflow.ellipsis),
          subtitle: Text(
            '${filas.length} renglón(es) · $validas listos'
            '${conErrores > 0 ? ' · $conErrores con errores' : ''}\n'
            'Corrige o desmarca los renglones con errores; solo se guardan los válidos marcados.',
          ),
          isThreeLine: true,
        ),
        for (final f in filas)
          _TarjetaFila(
            fila: f,
            errores: revision[f]!,
            actualiza: ListasViewModel.yaEnLista(cat, _grupo, f),
            conCuenta: cat.alumnoPorBoleta(f.boleta) != null,
            habilitada: !_guardando,
            onIncluir: (v) => setState(() => f.incluir = v),
            onEditar: () => _editar(f),
          ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: TextButton.icon(
            onPressed: _guardando ? null : _agregarFila,
            icon: const Icon(Icons.person_add_alt_1),
            label: const Text('Agregar un alumno que falta'),
          ),
        ),
      ],
    );
  }

  Widget _barraGuardar(List<FilaListaGrupo> filas) {
    final revision = ReglasListaGrupo.revisar(filas, claveGrupo: _grupo.clave);
    final n = filas.where((f) => f.incluir && revision[f]!.isEmpty).length;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
        child: FilledButton.icon(
          onPressed: n == 0 || _guardando ? null : () => _guardar(n),
          icon: _guardando
              ? const SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2.5))
              : const Icon(Icons.save_outlined),
          label: Text(n == 1 ? 'Guardar 1 alumno' : 'Guardar $n alumnos'),
        ),
      ),
    );
  }
}

class _TarjetaFila extends StatelessWidget {
  final FilaListaGrupo fila;
  final List<String> errores;
  final bool actualiza;
  final bool conCuenta;
  final bool habilitada;
  final ValueChanged<bool> onIncluir;
  final VoidCallback onEditar;

  const _TarjetaFila({
    required this.fila,
    required this.errores,
    required this.actualiza,
    required this.conCuenta,
    required this.habilitada,
    required this.onIncluir,
    required this.onEditar,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final (icono, color, estado) = !fila.incluir
        ? (Icons.block, p.cancelada, 'Excluido')
        : errores.isNotEmpty
            ? (Icons.error, context.colors.error, 'Con errores')
            : actualiza
                ? (Icons.sync, p.info, 'Ya estaba en la lista: se actualiza')
                : (Icons.check_circle, p.exito, conCuenta ? 'Listo · ya tiene cuenta' : 'Listo');
    final origen = fila.linea == 0 ? 'Agregado a mano' : 'Línea ${fila.linea}';
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(4, 4, 4, 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Checkbox(
              value: fila.incluir,
              semanticLabel: 'Incluir $origen',
              onChanged: habilitada ? (v) => onIncluir(v ?? false) : null,
            ),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(
                  '$origen · ${fila.boleta.isEmpty ? 'sin boleta' : fila.boleta}',
                  style: context.textos.labelLarge?.copyWith(color: context.colors.onSurfaceVariant),
                ),
                Text(fila.nombre.isEmpty ? 'Sin nombre' : fila.nombre, style: context.textos.titleMedium),
              ]),
            ),
            IconButton(
              tooltip: 'Corregir $origen',
              icon: const Icon(Icons.edit_outlined),
              onPressed: habilitada ? onEditar : null,
            ),
          ]),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Semantics(
                label: 'Estado: $estado',
                excludeSemantics: true,
                child: Row(children: [
                  Icon(icono, size: 18, color: color),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(estado, style: context.textos.labelLarge?.copyWith(color: color, fontWeight: FontWeight.w600)),
                  ),
                ]),
              ),
              for (final e in errores)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Icon(Icons.error_outline, size: 18, color: context.colors.error),
                    const SizedBox(width: 6),
                    Expanded(child: Text(e, style: context.textos.bodyMedium?.copyWith(color: context.colors.error))),
                  ]),
                ),
            ]),
          ),
        ]),
      ),
    );
  }
}

class _Punto extends StatelessWidget {
  final IconData icono;
  final String texto;
  const _Punto(this.icono, this.texto);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icono, size: 20, color: context.colors.primary),
          const SizedBox(width: 8),
          Expanded(child: Text(texto, style: context.textos.bodyMedium)),
        ]),
      );
}

