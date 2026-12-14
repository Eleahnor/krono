import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/vistas_estado.dart';
import '../../../data/importacion/lector_archivos.dart';
import '../../../data/providers.dart';
import '../../../domain/models/catalogo.dart';
import '../../../domain/models/trabajo_terminal.dart';
import '../../../domain/models/usuario.dart';
import '../../auth/viewmodels/sesion_viewmodel.dart';
import '../viewmodels/tt_viewmodel.dart';
import '../widgets/tt_widgets.dart';

/// Importación masiva de Trabajos Terminales desde un Excel (.xlsx) o CSV de
/// la CATT (RF-13).
///
/// Antes de escribir en la base se muestra una vista previa editable: cada
/// fila se valida contra el catálogo (RN-06) y la CATT puede corregirla,
/// excluirla o importarla; solo se guardan las filas válidas marcadas
/// (RNF-13).
class TTImportView extends ConsumerStatefulWidget {
  const TTImportView({super.key});

  @override
  ConsumerState<TTImportView> createState() => _TTImportViewState();
}

/// Resultado de validar una fila en la vista previa.
typedef _Revision = ({List<String> errores, bool actualiza});

class _TTImportViewState extends ConsumerState<TTImportView> {
  static const _ejemplo = 'folio,titulo,etapa,integrantes,directores,sinodales,seguimiento\n'
      '2027-A001,Sistema de citas para ESCOM,TT1,2023630001;2023630002,10001,'
      '10002;10003;10004,10005';

  List<FilaImportacionTT>? _filas;
  String? _origen;
  bool _leyendo = false;
  bool _importando = false;

  // ------------------------------------------------------------ lectura
  Future<void> _elegirArchivo() async {
    setState(() => _leyendo = true);
    try {
      final archivo = await FilePicker.pickFile(
        dialogTitle: 'Elige el Excel o CSV de Trabajos Terminales',
        type: FileType.custom,
        allowedExtensions: LectorArchivos.extensionesTabla,
      );
      if (archivo == null) return;
      final contenido = await LectorArchivos.leer(await archivo.readAsBytes(), archivo.name);
      if (!mounted) return;
      switch (contenido) {
        case TablaImportada(:final filas):
          _cargar(() => ref.read(ttViewModelProvider).leerTabla(filas), archivo.name);
        case TextoImportado():
          throw const AppException('Usa un archivo .xlsx o .csv.');
      }
    } on AppException catch (e) {
      if (mounted) Avisos.error(context, e);
    } catch (_) {
      if (mounted) {
        Avisos.error(
          context,
          const AppException('No se pudo abrir el archivo. Verifica que sea .xlsx o .csv e intenta de nuevo.'),
        );
      }
    } finally {
      if (mounted) setState(() => _leyendo = false);
    }
  }

  Future<void> _pegar() async {
    final texto = await showDialog<String>(
      context: context,
      builder: (_) => const _DialogoPegarCsv(),
    );
    if (texto == null || !mounted) return;
    _cargar(() => ref.read(ttViewModelProvider).leerCsv(texto), 'Texto pegado');
  }

  void _cargar(List<FilaImportacionTT> Function() leer, String origen) {
    try {
      final filas = leer();
      if (filas.isEmpty) {
        throw const AppException('El archivo no tiene filas de datos debajo del encabezado.');
      }
      setState(() {
        _filas = filas;
        _origen = origen;
      });
    } on AppException catch (e) {
      Avisos.error(context, e);
    } catch (_) {
      Avisos.error(
        context,
        const AppException('No se pudo leer el archivo. Revisa que tenga el encabezado de columnas.'),
      );
    }
  }

  Future<void> _descartar() async {
    final ok = await Avisos.confirmar(
      context,
      titulo: '¿Descartar la vista previa?',
      mensaje: 'Se perderán las correcciones hechas a las filas.',
      confirmar: 'Descartar',
    );
    if (ok && mounted) {
      setState(() {
        _filas = null;
        _origen = null;
      });
    }
  }

  // ---------------------------------------------------------- validación
  Map<FilaImportacionTT, _Revision> _revisar(List<FilaImportacionTT> filas, Catalogo cat) {
    // Folios repetidos entre las filas marcadas: solo una puede importarse.
    final lineasPorFolio = <String, List<int>>{};
    for (final f in filas.where((f) => f.incluir)) {
      final folio = f.folio.trim().toUpperCase();
      if (folio.isNotEmpty) lineasPorFolio.putIfAbsent(folio, () => []).add(f.linea);
    }
    final foliosExistentes = {for (final t in cat.trabajosTerminales) t.folio.trim().toUpperCase()};
    return {
      for (final f in filas)
        f: () {
          final errores = [...f.resolver(cat).errores];
          final folio = f.folio.trim().toUpperCase();
          final lineas = lineasPorFolio[folio] ?? const <int>[];
          if (f.incluir && lineas.length > 1) {
            errores.add('Folio repetido en las líneas ${lineas.join(', ')}; deja marcada solo una.');
          }
          return (errores: errores, actualiza: foliosExistentes.contains(folio));
        }(),
    };
  }

  Future<void> _importar(List<FilaImportacionTT> validas, int actualizaciones) async {
    if (actualizaciones > 0) {
      final ok = await Avisos.confirmar(
        context,
        titulo: '¿Actualizar TT existentes?',
        mensaje: actualizaciones == 1
            ? 'Una fila tiene el folio de un TT ya registrado; se reemplazará su integración.'
            : '$actualizaciones filas tienen el folio de TT ya registrados; se reemplazará su integración.',
        confirmar: 'Importar',
        destructiva: false,
      );
      if (!ok || !mounted) return;
    }
    setState(() => _importando = true);
    final n = validas.length;
    final ok = await Avisos.ejecutar(
      context,
      () => ref.read(ttViewModelProvider).importar(validas),
      exito: n == 1 ? 'Se importó 1 Trabajo Terminal' : 'Se importaron $n Trabajos Terminales',
    );
    if (!mounted) return;
    setState(() => _importando = false);
    if (ok) Navigator.pop(context);
  }

  Future<void> _editar(FilaImportacionTT fila) async {
    final cambio = await showDialog<bool>(
      context: context,
      builder: (_) => _DialogoEditarFila(fila: fila),
    );
    if (cambio == true) setState(() {});
  }

  // ---------------------------------------------------------------- vista
  @override
  Widget build(BuildContext context) {
    final yo = ref.watch(usuarioActualProvider);
    final catalogo = ref.watch(catalogoProvider);
    final filas = _filas;

    if (yo.rol != Rol.catt) {
      return Scaffold(
        appBar: AppBar(title: const Text('Importar TT')),
        body: const VistaVacia(
          icono: Icons.lock_outline,
          titulo: 'Solo para la CATT',
          mensaje: 'La importación masiva de Trabajos Terminales la realiza la CATT.',
        ),
      );
    }

    return PopScope(
      canPop: filas == null || _importando,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final salir = await Avisos.confirmar(
          context,
          titulo: '¿Salir sin importar?',
          mensaje: 'Se perderá la vista previa y sus correcciones.',
          confirmar: 'Salir',
        );
        if (salir && context.mounted) Navigator.pop(context);
      },
      child: switch (catalogo) {
        AsyncValue(:final value?) => filas == null ? _inicio() : _vistaPrevia(filas, value),
        _ => Scaffold(
            appBar: AppBar(title: const Text('Importar TT')),
            body: AsyncVista<Catalogo>(
              valor: catalogo,
              reintentar: () => ref.invalidate(catalogoProvider),
              datos: (_) => const SizedBox.shrink(),
            ),
          ),
      },
    );
  }

  Widget _inicio() => Scaffold(
        appBar: AppBar(title: const Text('Importar TT')),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: [
            Text(
              'Carga el listado de Trabajos Terminales del periodo. Antes de guardar '
              'verás una vista previa para corregir o descartar cada fila.',
              style: context.textos.bodyLarge,
            ),
            const SizedBox(height: 16),
            Card(
              margin: EdgeInsets.zero,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Semantics(
                    header: true,
                    child: Text('Columnas esperadas', style: context.textos.titleMedium),
                  ),
                  const SizedBox(height: 12),
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    for (final c in TTViewModel.columnas) Chip(label: Text(c)),
                  ]),
                  const SizedBox(height: 12),
                  const _Punto('Excel (.xlsx, primera hoja) o CSV. Se toma como encabezado la fila con '
                      '"folio" y "titulo"; el orden de las columnas no importa.'),
                  const _Punto('etapa: TT1, TT2 o TTR.'),
                  const _Punto('integrantes: boletas de 1 a 4 alumnos.'),
                  const _Punto('directores (1 o 2), sinodales (3) y seguimiento (1): '
                      'número de empleado o correo del profesor.'),
                  const _Punto('Separa varios valores de una misma celda con ";" o uno por renglón.'),
                  const SizedBox(height: 12),
                  Row(children: [
                    Expanded(child: Text('Ejemplo', style: context.textos.labelLarge)),
                    IconButton(
                      tooltip: 'Copiar ejemplo',
                      icon: const Icon(Icons.copy_outlined),
                      onPressed: () async {
                        await Clipboard.setData(const ClipboardData(text: _ejemplo));
                        if (mounted) Avisos.info(context, 'Ejemplo copiado al portapapeles');
                      },
                    ),
                  ]),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: context.colors.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: SelectableText(
                        _ejemplo,
                        style: context.textos.bodySmall?.copyWith(fontFamily: 'monospace'),
                      ),
                    ),
                  ),
                ]),
              ),
            ),
            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: _leyendo ? null : _elegirArchivo,
              icon: _leyendo
                  ? const SizedBox.square(
                      dimension: 20,
                      child: CircularProgressIndicator(strokeWidth: 2.5),
                    )
                  : const Icon(Icons.upload_file),
              label: const Text('Elegir Excel o CSV'),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: _leyendo ? null : _pegar,
              icon: const Icon(Icons.content_paste),
              label: const Text('Pegar desde Excel o CSV'),
            ),
          ],
        ),
      );

  Widget _vistaPrevia(List<FilaImportacionTT> filas, Catalogo cat) {
    final revision = _revisar(filas, cat);
    final validas = filas.where((f) => f.incluir && revision[f]!.errores.isEmpty).toList();
    final conErrores = filas.where((f) => revision[f]!.errores.isNotEmpty).length;
    final actualizaciones = validas.where((f) => revision[f]!.actualiza).length;
    final n = validas.length;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Vista previa'),
        actions: [
          IconButton(
            tooltip: 'Cargar otro archivo',
            icon: const Icon(Icons.restart_alt),
            onPressed: _importando ? null : _descartar,
          ),
        ],
      ),
      body: ListView.builder(
        padding: const EdgeInsets.only(bottom: 24),
        itemCount: filas.length + 1,
        itemBuilder: (_, i) {
          if (i == 0) {
            return _Resumen(
              origen: _origen ?? 'Archivo',
              total: filas.length,
              validas: n,
              conErrores: conErrores,
              actualizaciones: actualizaciones,
            );
          }
          final fila = filas[i - 1];
          return _TarjetaFila(
            fila: fila,
            revision: revision[fila]!,
            habilitada: !_importando,
            onIncluir: (v) => setState(() => fila.incluir = v),
            onEditar: () => _editar(fila),
          );
        },
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: FilledButton.icon(
            onPressed: n == 0 || _importando ? null : () => _importar(validas, actualizaciones),
            icon: _importando
                ? const SizedBox.square(
                    dimension: 20,
                    child: CircularProgressIndicator(strokeWidth: 2.5),
                  )
                : const Icon(Icons.cloud_upload_outlined),
            label: Text(n == 1 ? 'Importar 1 válida' : 'Importar $n válidas'),
          ),
        ),
      ),
    );
  }
}

/// Encabezado de la vista previa con conteos.
class _Resumen extends StatelessWidget {
  final String origen;
  final int total;
  final int validas;
  final int conErrores;
  final int actualizaciones;

  const _Resumen({
    required this.origen,
    required this.total,
    required this.validas,
    required this.conErrores,
    required this.actualizaciones,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(Icons.description_outlined, color: context.colors.onSurfaceVariant),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              '$origen · $total fila(s)',
              style: context.textos.titleSmall,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ]),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 8, children: [
          _Conteo(icono: Icons.check_circle, color: p.exito, texto: '$validas lista(s) para importar'),
          if (conErrores > 0)
            _Conteo(icono: Icons.error, color: context.colors.error, texto: '$conErrores con errores'),
          if (actualizaciones > 0)
            _Conteo(icono: Icons.sync, color: p.info, texto: '$actualizaciones actualizan TT existentes'),
        ]),
        const SizedBox(height: 8),
        Text(
          'Corrige las filas con errores con el botón de editar o desmárcalas. '
          'Solo se importarán las filas válidas marcadas.',
          style: context.textos.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
        ),
      ]),
    );
  }
}

class _Conteo extends StatelessWidget {
  final IconData icono;
  final Color color;
  final String texto;

  const _Conteo({required this.icono, required this.color, required this.texto});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: color.withValues(alpha: .10),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: color.withValues(alpha: .5)),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icono, size: 18, color: color),
          const SizedBox(width: 6),
          Text(texto, style: context.textos.labelMedium?.copyWith(color: color, fontWeight: FontWeight.w600)),
        ]),
      );
}

/// Tarjeta editable de una fila del archivo.
class _TarjetaFila extends StatelessWidget {
  final FilaImportacionTT fila;
  final _Revision revision;
  final bool habilitada;
  final ValueChanged<bool> onIncluir;
  final VoidCallback onEditar;

  const _TarjetaFila({
    required this.fila,
    required this.revision,
    required this.habilitada,
    required this.onIncluir,
    required this.onEditar,
  });

  static int _cuenta(String texto) => FilaImportacionTT.lista(texto).length;

  @override
  Widget build(BuildContext context) {
    final errores = revision.errores;
    final valida = errores.isEmpty;
    final p = context.palette;
    final etapa = EtapaTTX.desdeTexto(fila.etapa);
    final (icono, color, estado) = !fila.incluir
        ? (Icons.block, p.cancelada, 'Excluida')
        : valida
            ? (Icons.check_circle, p.exito, revision.actualiza ? 'Actualizará el TT existente' : 'Lista para importar')
            : (Icons.error, context.colors.error, 'Con errores');
    final titulo = fila.titulo.trim().isEmpty ? 'Sin título' : fila.titulo.trim();
    final folio = fila.folio.trim().isEmpty ? 'sin folio' : fila.folio.trim();

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(4, 8, 4, 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Checkbox(
              value: fila.incluir,
              semanticLabel: 'Incluir línea ${fila.linea} en la importación',
              onChanged: habilitada ? (v) => onIncluir(v ?? false) : null,
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(
                    'Línea ${fila.linea} · Folio $folio',
                    style: context.textos.labelLarge?.copyWith(color: context.colors.onSurfaceVariant),
                  ),
                  const SizedBox(height: 2),
                  Text(titulo, style: context.textos.titleMedium, maxLines: 2, overflow: TextOverflow.ellipsis),
                ]),
              ),
            ),
            IconButton(
              tooltip: 'Editar línea ${fila.linea}',
              icon: const Icon(Icons.edit_outlined),
              onPressed: habilitada ? onEditar : null,
            ),
          ]),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 0),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Wrap(spacing: 12, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                if (etapa != null) EtapaTTChip(etapa),
                Text('${_cuenta(fila.integrantes)} alumno(s)'),
                Text('${_cuenta(fila.directores)} director(es)'),
                Text('${_cuenta(fila.sinodales)} sinodal(es)'),
                Text(fila.seguimiento.trim().isEmpty ? 'Sin seguimiento' : 'Con seguimiento'),
              ]),
              const SizedBox(height: 8),
              Semantics(
                label: 'Estado: $estado',
                excludeSemantics: true,
                child: Row(children: [
                  Icon(icono, size: 18, color: color),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      estado,
                      style: context.textos.labelLarge?.copyWith(color: color, fontWeight: FontWeight.w600),
                    ),
                  ),
                ]),
              ),
              for (final e in errores)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Icon(Icons.error_outline, size: 18, color: context.colors.error),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(e, style: context.textos.bodyMedium?.copyWith(color: context.colors.error)),
                    ),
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
  final String texto;
  const _Punto(this.texto);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(
            padding: const EdgeInsets.only(top: 2, right: 8),
            child: Icon(Icons.chevron_right, size: 18, color: context.colors.primary),
          ),
          Expanded(child: Text(texto, style: context.textos.bodyMedium)),
        ]),
      );
}

/// Diálogo para pegar un CSV o celdas copiadas de Excel.
class _DialogoPegarCsv extends StatefulWidget {
  const _DialogoPegarCsv();

  @override
  State<_DialogoPegarCsv> createState() => _DialogoPegarCsvState();
}

class _DialogoPegarCsvState extends State<_DialogoPegarCsv> {
  final _texto = TextEditingController();

  @override
  void dispose() {
    _texto.dispose();
    super.dispose();
  }

  Future<void> _desdePortapapeles() async {
    final datos = await Clipboard.getData(Clipboard.kTextPlain);
    final texto = datos?.text;
    if (texto == null || texto.isEmpty) {
      if (mounted) Avisos.info(context, 'El portapapeles está vacío');
      return;
    }
    _texto.text = texto;
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Pegar datos'),
        scrollable: true,
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(
            'Copia las celdas en Excel (incluye el encabezado: ${TTViewModel.columnas.join(', ')}) '
            'o pega el contenido de un CSV.',
            style: context.textos.bodyMedium,
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _texto,
            autofocus: true,
            minLines: 6,
            maxLines: 12,
            keyboardType: TextInputType.multiline,
            style: context.textos.bodySmall?.copyWith(fontFamily: 'monospace'),
            decoration: const InputDecoration(
              labelText: 'Datos',
              alignLabelWithHint: true,
            ),
          ),
          const SizedBox(height: 8),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              onPressed: _desdePortapapeles,
              icon: const Icon(Icons.content_paste_go),
              label: const Text('Pegar del portapapeles'),
            ),
          ),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
          ListenableBuilder(
            listenable: _texto,
            builder: (context, _) => FilledButton(
              onPressed: _texto.text.trim().isEmpty ? null : () => Navigator.pop(context, _texto.text),
              child: const Text('Revisar'),
            ),
          ),
        ],
      );
}

/// Diálogo para corregir los campos de una fila antes de importarla.
class _DialogoEditarFila extends StatefulWidget {
  final FilaImportacionTT fila;
  const _DialogoEditarFila({required this.fila});

  @override
  State<_DialogoEditarFila> createState() => _DialogoEditarFilaState();
}

class _DialogoEditarFilaState extends State<_DialogoEditarFila> {
  late final _folio = TextEditingController(text: widget.fila.folio);
  late final _titulo = TextEditingController(text: widget.fila.titulo);
  late final _etapa = TextEditingController(text: widget.fila.etapa);
  late final _integrantes = TextEditingController(text: widget.fila.integrantes);
  late final _directores = TextEditingController(text: widget.fila.directores);
  late final _sinodales = TextEditingController(text: widget.fila.sinodales);
  late final _seguimiento = TextEditingController(text: widget.fila.seguimiento);

  List<TextEditingController> get _todos =>
      [_folio, _titulo, _etapa, _integrantes, _directores, _sinodales, _seguimiento];

  @override
  void dispose() {
    for (final c in _todos) {
      c.dispose();
    }
    super.dispose();
  }

  void _aplicar() {
    widget.fila
      ..folio = _folio.text.trim()
      ..titulo = _titulo.text.trim()
      ..etapa = _etapa.text.trim().toUpperCase()
      ..integrantes = _integrantes.text.trim()
      ..directores = _directores.text.trim()
      ..sinodales = _sinodales.text.trim()
      ..seguimiento = _seguimiento.text.trim();
    Navigator.pop(context, true);
  }

  Widget _campo(TextEditingController c, String etiqueta, {String? ayuda, int maxLines = 1, bool mayusculas = false}) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextField(
          controller: c,
          minLines: 1,
          maxLines: maxLines,
          textCapitalization: mayusculas ? TextCapitalization.characters : TextCapitalization.sentences,
          decoration: InputDecoration(labelText: etiqueta, helperText: ayuda, helperMaxLines: 2),
        ),
      );

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text('Editar línea ${widget.fila.linea}'),
        scrollable: true,
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          _campo(_folio, 'Folio', mayusculas: true),
          _campo(_titulo, 'Título', maxLines: 3),
          _campo(_etapa, 'Etapa', ayuda: 'TT1, TT2 o TTR', mayusculas: true),
          _campo(_integrantes, 'Integrantes', ayuda: 'Boletas separadas por ";"', maxLines: 2),
          _campo(_directores, 'Directores', ayuda: 'No. de empleado o correo, separados por ";"', maxLines: 2),
          _campo(_sinodales, 'Sinodales', ayuda: 'Tres profesores separados por ";"', maxLines: 2),
          _campo(_seguimiento, 'Seguimiento', ayuda: 'No. de empleado o correo'),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar')),
          FilledButton(onPressed: _aplicar, child: const Text('Aplicar')),
        ],
      );
}
