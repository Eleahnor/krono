import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/vistas_estado.dart';
import '../../../data/providers.dart';
import '../../../domain/models/catalogo.dart';
import '../../../domain/models/trabajo_terminal.dart';
import '../../../domain/models/usuario.dart';
import '../../../domain/rules/reglas_tt.dart';
import '../../auth/viewmodels/sesion_viewmodel.dart';
import '../viewmodels/tt_viewmodel.dart';
import '../widgets/tt_widgets.dart';
import 'tt_detalle_view.dart';
import 'tt_form_view.dart';
import 'tt_import_view.dart';

/// Lista de Trabajos Terminales visibles para el usuario.
///
/// La CATT ve todos y puede registrarlos o importarlos (RF-13); los profesores
/// ven aquellos en los que participan y pueden registrar uno manualmente
/// (RF-14); los alumnos solo consultan el suyo.
class TTListView extends ConsumerStatefulWidget {
  const TTListView({super.key});

  @override
  ConsumerState<TTListView> createState() => _TTListViewState();
}

class _TTListViewState extends ConsumerState<TTListView> {
  final _busqueda = TextEditingController();
  String _consulta = '';
  EtapaTT? _etapa;

  @override
  void dispose() {
    _busqueda.dispose();
    super.dispose();
  }

  void _abrir(Widget vista) =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => vista));

  void _limpiarFiltros() {
    _busqueda.clear();
    setState(() {
      _consulta = '';
      _etapa = null;
    });
  }

  Future<void> _recargar() async {
    ref.invalidate(catalogoProvider);
    await ref.read(misTTProvider.future);
  }

  List<TrabajoTerminal> _filtrar(List<TrabajoTerminal> lista) {
    final q = normalizarBusqueda(_consulta);
    return lista.where((t) {
      if (_etapa != null && t.etapa != _etapa) return false;
      if (q.isEmpty) return true;
      return normalizarBusqueda(t.folio).contains(q) || normalizarBusqueda(t.titulo).contains(q);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final yo = ref.watch(usuarioActualProvider);
    final tts = ref.watch(misTTProvider);
    final catalogo = ref.watch(catalogoProvider).value;
    final esCatt = yo.rol == Rol.catt;
    final puedeCrear = esCatt || yo.atiendeCitas;

    return Scaffold(
      appBar: AppBar(
        title: Text(esCatt ? 'Trabajos Terminales' : 'Mis Trabajos Terminales'),
        actions: [
          if (esCatt)
            IconButton(
              tooltip: 'Importar CSV',
              icon: const Icon(Icons.upload_file),
              onPressed: () => _abrir(const TTImportView()),
            ),
        ],
      ),
      floatingActionButton: puedeCrear
          ? FloatingActionButton.extended(
              heroTag: null, // varias pestañas del shell tienen FAB a la vez
              tooltip: 'Registrar un Trabajo Terminal',
              onPressed: () => _abrir(const TTFormView()),
              icon: const Icon(Icons.add),
              label: const Text('Nuevo TT'),
            )
          : null,
      body: AsyncVista<List<TrabajoTerminal>>(
        valor: tts,
        reintentar: _recargar,
        datos: (lista) {
          if (lista.isEmpty) return _vacia(yo, esCatt);
          final filtrados = _filtrar(lista);
          return RefreshIndicator(
            onRefresh: _recargar,
            child: CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                SliverToBoxAdapter(child: _filtros(lista.length, filtrados.length)),
                if (filtrados.isEmpty)
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: VistaVacia(
                      icono: Icons.search_off,
                      titulo: 'Sin resultados',
                      mensaje: 'Ningún TT coincide con la búsqueda o la etapa elegida.',
                      accion: OutlinedButton.icon(
                        onPressed: _limpiarFiltros,
                        icon: const Icon(Icons.filter_alt_off_outlined),
                        label: const Text('Limpiar filtros'),
                      ),
                    ),
                  )
                else
                  SliverPadding(
                    padding: const EdgeInsets.only(bottom: 96),
                    sliver: SliverList.builder(
                      itemCount: filtrados.length,
                      itemBuilder: (_, i) => _TarjetaTT(
                        tt: filtrados[i],
                        catalogo: catalogo,
                        onTap: () => _abrir(TTDetalleView(ttId: filtrados[i].id)),
                      ),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _filtros(int total, int visibles) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SearchBar(
            controller: _busqueda,
            hintText: 'Buscar por folio o título',
            leading: const Icon(Icons.search),
            elevation: const WidgetStatePropertyAll(0),
            onChanged: (v) => setState(() => _consulta = v),
            trailing: [
              if (_consulta.isNotEmpty)
                IconButton(
                  tooltip: 'Borrar búsqueda',
                  icon: const Icon(Icons.close),
                  onPressed: () {
                    _busqueda.clear();
                    setState(() => _consulta = '');
                  },
                ),
            ],
          ),
          const SizedBox(height: 8),
          Semantics(
            label: 'Filtrar por etapa',
            container: true,
            child: Wrap(spacing: 8, runSpacing: 4, children: [
              for (final e in EtapaTT.values)
                FilterChip(
                  label: Text(e.etiqueta),
                  tooltip: 'Mostrar solo ${e.etiqueta}',
                  selected: _etapa == e,
                  onSelected: (sel) => setState(() => _etapa = sel ? e : null),
                ),
            ]),
          ),
          const SizedBox(height: 4),
          Text(
            visibles == total ? '$total TT' : '$visibles de $total TT',
            style: context.textos.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
          ),
        ]),
      );

  Widget _vacia(Usuario yo, bool esCatt) {
    if (esCatt) {
      return VistaVacia(
        icono: Icons.workspaces_outline,
        titulo: 'Aún no hay Trabajos Terminales',
        mensaje: 'Importa el CSV del periodo o registra uno manualmente con "Nuevo TT".',
        accion: FilledButton.icon(
          onPressed: () => _abrir(const TTImportView()),
          icon: const Icon(Icons.upload_file),
          label: const Text('Importar CSV'),
        ),
      );
    }
    if (yo.atiendeCitas) {
      return const VistaVacia(
        icono: Icons.workspaces_outline,
        titulo: 'No participas en ningún TT',
        mensaje: 'Cuando la CATT te asigne como director, sinodal o seguimiento '
            'aparecerá aquí. También puedes registrar un TT que dirijas con "Nuevo TT".',
      );
    }
    return const VistaVacia(
      icono: Icons.workspaces_outline,
      titulo: 'Aún no tienes Trabajo Terminal',
      mensaje: 'Cuando la CATT o tu director registren tu TT, lo verás aquí '
          'con tus directores, sinodales y avance de citas.',
    );
  }
}

/// Tarjeta resumida de un TT.
class _TarjetaTT extends StatelessWidget {
  final TrabajoTerminal tt;
  final Catalogo? catalogo;
  final VoidCallback onTap;

  const _TarjetaTT({required this.tt, required this.catalogo, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final faltantes = ReglasTT.faltantes(tt);
    final directores = tt.directorIds.map((id) => catalogo?.nombreDe(id) ?? 'Profesor').join(', ');
    final integrantes = tt.alumnoIds.length;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 8, 14),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  EtapaTTChip(tt.etapa),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Folio ${tt.folio}',
                      style: context.textos.labelLarge?.copyWith(color: context.colors.onSurfaceVariant),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ]),
                const SizedBox(height: 8),
                Text(
                  tt.titulo,
                  style: context.textos.titleMedium,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 6),
                _Dato(
                  icono: Icons.groups_outlined,
                  texto: integrantes == 1 ? '1 integrante' : '$integrantes integrantes',
                ),
                if (directores.isNotEmpty) _Dato(icono: Icons.person_outline, texto: directores),
                if (faltantes.isNotEmpty)
                  _Dato(
                    icono: Icons.warning_amber_rounded,
                    texto: 'Integración incompleta',
                    color: context.palette.advertencia,
                  ),
              ]),
            ),
            Icon(Icons.chevron_right, color: context.colors.onSurfaceVariant),
          ]),
        ),
      ),
    );
  }
}

class _Dato extends StatelessWidget {
  final IconData icono;
  final String texto;
  final Color? color;

  const _Dato({required this.icono, required this.texto, this.color});

  @override
  Widget build(BuildContext context) {
    final c = color ?? context.colors.onSurfaceVariant;
    return Padding(
      padding: const EdgeInsets.only(top: 2),
      child: Row(children: [
        Icon(icono, size: 18, color: c),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            texto,
            style: context.textos.bodyMedium?.copyWith(color: c),
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ]),
    );
  }
}
