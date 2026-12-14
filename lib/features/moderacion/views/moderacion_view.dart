import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/horario_academico.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/campus.dart';
import '../../../core/utils/validadores.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/vistas_estado.dart';
import '../../../data/providers.dart';
import '../../../domain/models/academico.dart';
import '../../../domain/models/catalogo.dart';
import '../../croquis/views/croquis_view.dart';
import '../../horario/viewmodels/horario_viewmodel.dart';

/// Grupo con sus datos ya resueltos y un índice de búsqueda normalizado.
typedef _FilaGrupo = ({
  Grupo grupo,
  String materia,
  String profesor,
  List<ClaseHorario> sesiones,
  String indice,
});

/// Resultado del diálogo "Corregir salón".
typedef _Correccion = ({String salon, bool esLaboratorio});

/// Panel del Moderador de espacios (RF-10).
///
/// Lista todos los grupos del catálogo con su materia, profesor y sesiones,
/// permite buscar por materia, grupo o salón, filtrar laboratorios y corregir
/// el salón de un grupo; el cambio se refleja en el horario de todos sus
/// alumnos y profesores. También da acceso al croquis (RF-11) para ubicar un
/// salón o editar las coordenadas de los edificios.
class ModeracionView extends ConsumerStatefulWidget {
  const ModeracionView({super.key});

  @override
  ConsumerState<ModeracionView> createState() => _ModeracionViewState();
}

class _ModeracionViewState extends ConsumerState<ModeracionView> {
  final _busqueda = TextEditingController();
  bool _soloLaboratorios = false;

  /// Índice memorizado por instancia de [Catalogo] (se reconstruye solo
  /// cuando cambian los datos, no en cada tecla).
  Catalogo? _catalogoIndexado;
  List<_FilaGrupo> _filas = const [];

  @override
  void dispose() {
    _busqueda.dispose(); // RNF-11
    super.dispose();
  }

  // ------------------------------------------------------------- datos
  List<_FilaGrupo> _indexar(Catalogo cat) {
    if (identical(cat, _catalogoIndexado)) return _filas;
    final filas = <_FilaGrupo>[];
    for (final g in cat.grupos) {
      final m = cat.materia(g.materiaId);
      final materia = m?.nombre ?? 'Materia sin nombre';
      final profesor = g.profesorId == null ? 'Sin profesor asignado' : cat.nombreDe(g.profesorId);
      final sesiones = cat.clasesDeGrupo(g.id)
        ..sort((a, b) {
          final d = a.diaSemana.compareTo(b.diaSemana);
          return d != 0 ? d : a.horaInicio.compareTo(b.horaInicio);
        });
      final indice = _normalizar([
        materia,
        m?.clave ?? '',
        g.clave,
        profesor,
        for (final s in sesiones) s.salon,
      ].join(' '));
      filas.add((grupo: g, materia: materia, profesor: profesor, sesiones: sesiones, indice: indice));
    }
    filas.sort((a, b) {
      final m = a.materia.compareTo(b.materia);
      return m != 0 ? m : a.grupo.clave.compareTo(b.grupo.clave);
    });
    _catalogoIndexado = cat;
    _filas = filas;
    return filas;
  }

  List<_FilaGrupo> _filtrar(List<_FilaGrupo> filas) {
    final terminos = _normalizar(_busqueda.text)
        .split(RegExp(r'\s+'))
        .where((t) => t.isNotEmpty)
        .toList();
    return filas
        .where((f) =>
            (!_soloLaboratorios || f.sesiones.any((s) => s.esLaboratorio)) &&
            terminos.every(f.indice.contains))
        .toList();
  }

  void _limpiarFiltros() => setState(() {
        _busqueda.clear();
        _soloLaboratorios = false;
      });

  // ------------------------------------------------------------- acciones
  Future<void> _corregir(_FilaGrupo f) async {
    final primera = f.sesiones.firstOrNull;
    final r = await showDialog<_Correccion>(
      context: context,
      builder: (_) => _DialogoCorregirSalon(
        titulo: '${f.materia} · Grupo ${f.grupo.clave}',
        salonInicial: primera?.salon ?? '',
        laboratorioInicial: primera?.esLaboratorio ?? false,
        numeroSesiones: f.sesiones.length,
      ),
    );
    if (r == null || !mounted) return;
    await Avisos.ejecutar(
      context,
      () => ref
          .read(moderacionViewModelProvider)
          .corregirSalon(f.grupo, salon: r.salon, esLaboratorio: r.esLaboratorio),
      exito: 'Salón del grupo ${f.grupo.clave} actualizado',
    );
  }

  void _abrirCroquis({String? ubicacion, String? titulo}) => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => CroquisView(ubicacion: ubicacion, titulo: titulo)),
      );

  // ------------------------------------------------------------- vista
  @override
  Widget build(BuildContext context) {
    final catalogo = ref.watch(catalogoProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Moderación de espacios'),
        actions: [
          IconButton(
            tooltip: 'Croquis y coordenadas de edificios',
            onPressed: _abrirCroquis,
            icon: const Icon(Icons.map_outlined),
          ),
        ],
      ),
      body: AsyncVista(
        valor: catalogo,
        reintentar: () => ref.invalidate(catalogoProvider),
        datos: _contenido,
      ),
    );
  }

  Widget _contenido(Catalogo cat) {
    final filas = _indexar(cat);
    if (filas.isEmpty) {
      return const VistaVacia(
        icono: Icons.class_outlined,
        titulo: 'Aún no hay grupos registrados',
        mensaje: 'Cuando alumnos o profesores capturen su horario, los grupos '
            'aparecerán aquí para revisar sus salones.',
      );
    }
    final visibles = _filtrar(filas);
    return Column(children: [
      _filtros(),
      Expanded(
        child: visibles.isEmpty
            ? VistaVacia(
                icono: Icons.search_off,
                titulo: 'Sin resultados',
                mensaje: 'Ningún grupo coincide con la búsqueda o el filtro.',
                accion: OutlinedButton.icon(
                  onPressed: _limpiarFiltros,
                  icon: const Icon(Icons.filter_alt_off_outlined),
                  label: const Text('Limpiar filtros'),
                ),
              )
            : ListView.builder(
                padding: const EdgeInsets.only(bottom: 24),
                itemCount: visibles.length + 1,
                itemBuilder: (context, i) {
                  if (i == 0) return _encabezado(visibles.length, filas.length);
                  final f = visibles[i - 1];
                  final salon = f.sesiones.firstOrNull?.salon.trim() ?? '';
                  return _TarjetaGrupo(
                    key: ValueKey(f.grupo.id),
                    fila: f,
                    onCorregir: f.sesiones.isEmpty ? null : () => _corregir(f),
                    onCroquis: salon.isEmpty
                        ? null
                        : () => _abrirCroquis(ubicacion: salon, titulo: 'Salón $salon'),
                  );
                },
              ),
      ),
    ]);
  }

  Widget _filtros() => Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          TextField(
            controller: _busqueda,
            onChanged: (_) => setState(() {}),
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              labelText: 'Buscar',
              hintText: 'Materia, grupo o salón',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: _busqueda.text.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Limpiar búsqueda',
                      onPressed: () => setState(_busqueda.clear),
                      icon: const Icon(Icons.clear),
                    ),
            ),
          ),
          const SizedBox(height: 8),
          FilterChip(
            avatar: const Icon(Icons.science_outlined),
            label: const Text('Solo laboratorios'),
            tooltip: 'Mostrar solo grupos con sesiones en laboratorio',
            selected: _soloLaboratorios,
            onSelected: (v) => setState(() => _soloLaboratorios = v),
          ),
        ]),
      );

  Widget _encabezado(int visibles, int total) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Semantics(
            liveRegion: true,
            child: Text(
              visibles == total ? '$total grupos' : 'Mostrando $visibles de $total grupos',
              style: context.textos.labelLarge,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Al corregir el salón de un grupo, el cambio se refleja en el horario '
            'de todos sus alumnos y profesores.',
            style: context.textos.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
          ),
        ]),
      );
}

/// Quita mayúsculas y acentos para que "fisica" encuentre "Física".
String _normalizar(String texto) {
  const conAcento = 'áéíóúü';
  const sinAcento = 'aeiouu';
  var r = texto.toLowerCase();
  for (var i = 0; i < conAcento.length; i++) {
    r = r.replaceAll(conAcento[i], sinAcento[i]);
  }
  return r;
}

/// Tarjeta de un grupo con sus sesiones y acciones de moderación (RF-10).
class _TarjetaGrupo extends StatelessWidget {
  final _FilaGrupo fila;
  final VoidCallback? onCorregir;
  final VoidCallback? onCroquis;

  const _TarjetaGrupo({super.key, required this.fila, this.onCorregir, this.onCroquis});

  @override
  Widget build(BuildContext context) {
    final secundario = context.textos.bodyMedium?.copyWith(color: context.colors.onSurfaceVariant);
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 12, 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(fila.materia, style: context.textos.titleMedium),
          const SizedBox(height: 2),
          Text('Grupo ${fila.grupo.clave} · ${fila.profesor}', style: secundario),
          const SizedBox(height: 8),
          if (fila.sesiones.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Text('Sin sesiones registradas', style: secundario),
            )
          else
            for (final s in fila.sesiones) _FilaSesion(sesion: s),
          const SizedBox(height: 4),
          OverflowBar(
            alignment: MainAxisAlignment.end,
            overflowAlignment: OverflowBarAlignment.end,
            spacing: 8,
            overflowSpacing: 4,
            children: [
              TextButton.icon(
                onPressed: onCroquis,
                icon: const Icon(Icons.map_outlined),
                label: const Text('Ver en croquis'),
              ),
              FilledButton.tonalIcon(
                onPressed: onCorregir,
                icon: const Icon(Icons.edit_location_alt_outlined),
                label: const Text('Corregir salón'),
              ),
            ],
          ),
        ]),
      ),
    );
  }
}

/// Renglón de una sesión: día, horario, salón y si es laboratorio.
class _FilaSesion extends StatelessWidget {
  final ClaseHorario sesion;
  const _FilaSesion({required this.sesion});

  @override
  Widget build(BuildContext context) {
    final s = sesion;
    final salon = s.salon.trim().isEmpty ? 'Sin salón' : 'Salón: ${s.salon.trim()}';
    final lugar = descripcionSalon(s.salon.trim());
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(
          s.esLaboratorio ? Icons.science_outlined : Icons.meeting_room_outlined,
          size: 20,
          color: context.colors.primary,
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(
              '${HorarioAcademico.nombreDia(s.diaSemana)} · ${s.horaInicio}–${s.horaFin}',
              style: context.textos.bodyMedium,
            ),
            Text(
              '$salon · Laboratorio: ${s.esLaboratorio ? 'sí' : 'no'}',
              style: context.textos.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
            ),
            if (lugar != s.salon.trim())
              Text(
                lugar,
                style: context.textos.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
              ),
          ]),
        ),
      ]),
    );
  }
}

/// Diálogo para corregir el salón de un grupo (RF-10). Devuelve un
/// [_Correccion] o `null` si se cancela.
class _DialogoCorregirSalon extends StatefulWidget {
  final String titulo;
  final String salonInicial;
  final bool laboratorioInicial;
  final int numeroSesiones;

  const _DialogoCorregirSalon({
    required this.titulo,
    required this.salonInicial,
    required this.laboratorioInicial,
    required this.numeroSesiones,
  });

  @override
  State<_DialogoCorregirSalon> createState() => _DialogoCorregirSalonState();
}

class _DialogoCorregirSalonState extends State<_DialogoCorregirSalon> {
  final _form = GlobalKey<FormState>();
  late final _salon = TextEditingController(text: widget.salonInicial);
  late bool _laboratorio = widget.laboratorioInicial;

  @override
  void dispose() {
    _salon.dispose(); // RNF-11
    super.dispose();
  }

  void _guardar() {
    if (!(_form.currentState?.validate() ?? false)) return;
    Navigator.pop<_Correccion>(context, (salon: _salon.text.trim(), esLaboratorio: _laboratorio));
  }

  @override
  Widget build(BuildContext context) {
    final texto = _salon.text.trim();
    final descripcion = descripcionSalon(texto);
    final sesiones = widget.numeroSesiones == 1 ? 'la sesión' : 'las ${widget.numeroSesiones} sesiones';
    return AlertDialog(
      icon: const Icon(Icons.edit_location_alt_outlined),
      title: const Text('Corregir salón'),
      content: SingleChildScrollView(
        child: Form(
          key: _form,
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(widget.titulo, style: context.textos.titleSmall),
            const SizedBox(height: 16),
            TextFormField(
              controller: _salon,
              autofocus: true,
              autovalidateMode: AutovalidateMode.onUserInteraction,
              validator: Validadores.salon,
              textInputAction: TextInputAction.done,
              onChanged: (_) => setState(() {}),
              onFieldSubmitted: (_) => _guardar(),
              decoration: InputDecoration(
                labelText: 'Salón o laboratorio',
                hintText: 'Ej. 1203 o Lab 2',
                helperText: descripcion != texto ? descripcion : 'Edificio + piso + salón, o texto para laboratorios',
                helperMaxLines: 2,
                prefixIcon: const Icon(Icons.meeting_room_outlined),
              ),
            ),
            const SizedBox(height: 8),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              secondary: const Icon(Icons.science_outlined),
              title: const Text('Es laboratorio'),
              value: _laboratorio,
              onChanged: (v) => setState(() => _laboratorio = v),
            ),
            const SizedBox(height: 8),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(Icons.info_outline, size: 20, color: context.colors.onSurfaceVariant),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'El cambio se aplicará a $sesiones del grupo y se reflejará en el '
                  'horario de todos los alumnos y profesores del grupo.',
                  style: context.textos.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
                ),
              ),
            ]),
          ]),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
        FilledButton(onPressed: _guardar, child: const Text('Guardar')),
      ],
    );
  }
}
