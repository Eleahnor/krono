import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/campus.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/vistas_estado.dart';
import '../../../data/providers.dart';
import '../../../domain/models/academico.dart';
import '../../../domain/models/usuario.dart';
import '../../auth/viewmodels/sesion_viewmodel.dart';
import '../../horario/viewmodels/horario_viewmodel.dart';
import '../plano_escom.dart';

/// Croquis interactivo de ESCOM (RF-11, RNF-14).
///
/// Dibuja el plano del campus con [PlanoEscomPainter] (vectorial, con zoom y
/// paneo). Si recibe [ubicacion] (salón `3114`, cubículo o "Lab 3") resalta el
/// edificio, coloca un pin y muestra la planta del piso con el salón marcado.
///
/// El Moderador de espacios puede activar "Editar coordenadas" para mover el
/// pin de cada edificio tocando el plano (RF-11).
class CroquisView extends ConsumerStatefulWidget {
  /// Salón, cubículo o texto libre a resaltar (p. ej. "1203" o "Lab 3").
  final String? ubicacion;

  /// Título del AppBar; por defecto "Croquis de ESCOM".
  final String? titulo;

  const CroquisView({super.key, this.ubicacion, this.titulo});

  @override
  ConsumerState<CroquisView> createState() => _CroquisViewState();
}

class _CroquisViewState extends ConsumerState<CroquisView> with TickerProviderStateMixin {
  static const _proporcion = PlanoEscom.proporcion;
  static const _escalaEnfoque = 1.6;

  final _transformacion = TransformationController();
  late final AnimationController _pulso;
  late final AnimationController _zoom;
  Animatable<Matrix4>? _tweenZoom;

  late final UbicacionEscom? _ubicacion = UbicacionEscom.desde(widget.ubicacion);
  String? _seleccionadoId;
  int? _piso;
  bool _editando = false;
  bool _esModerador = false;
  bool _sinAnimaciones = false;
  bool _enfoqueInicialPendiente = true;

  /// Tamaño del área visible del mapa (para centrar un edificio al enfocarlo).
  Size? _viewport;

  bool get _modoEdicion => _editando && _esModerador;

  @override
  void initState() {
    super.initState();
    _pulso = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400));
    _zoom = AnimationController(vsync: this, duration: const Duration(milliseconds: 350))
      ..addListener(_aplicarZoom);
    _seleccionadoId = _ubicacion?.edificioId;
    _piso = _ubicacion?.piso;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sinAnimaciones = MediaQuery.disableAnimationsOf(context);
    _actualizarPulso();
  }

  @override
  void dispose() {
    // RNF-11: liberar controladores.
    _pulso.dispose();
    _zoom.dispose();
    _transformacion.dispose();
    super.dispose();
  }

  // ------------------------------------------------------------- animaciones
  void _actualizarPulso() {
    final animar = _seleccionadoId != null && !_sinAnimaciones;
    if (animar && !_pulso.isAnimating) {
      _pulso.repeat();
    } else if (!animar && _pulso.isAnimating) {
      _pulso.stop();
    }
  }

  void _aplicarZoom() {
    final tween = _tweenZoom;
    if (tween != null) _transformacion.value = tween.evaluate(_zoom);
  }

  void _animarA(Matrix4 destino) {
    _zoom.stop();
    if (_sinAnimaciones) {
      _transformacion.value = destino;
      return;
    }
    _tweenZoom = Matrix4Tween(begin: _transformacion.value.clone(), end: destino)
        .chain(CurveTween(curve: Curves.easeInOutCubic));
    _zoom.forward(from: 0);
  }

  /// Tamaño del lienzo que contiene al plano (puede ser más ancho que la
  /// pantalla: en vertical el plano usa toda la altura y se desplaza de lado).
  static Size _lienzo(Size v) {
    final plano = _plano(v);
    return Size(math.max(v.width, plano.width), math.max(v.height, plano.height));
  }

  /// Tamaño del plano: llena la altura disponible conservando su proporción.
  static Size _plano(Size v) {
    final ancho = math.max(v.width, v.height * _proporcion);
    return Size(ancho, ancho / _proporcion);
  }

  /// Vista inicial: todo el alto del plano, centrado horizontalmente.
  Matrix4 _vistaCentrada() {
    final v = _viewport;
    if (v == null || v.isEmpty) return Matrix4.identity();
    final l = _lienzo(v);
    return Matrix4.translationValues((v.width - l.width) / 2, (v.height - l.height) / 2, 0);
  }

  void _restablecerZoom() => _animarA(_vistaCentrada());

  /// Acerca el plano y centra el edificio en pantalla.
  void _enfocar(Edificio e) {
    final v = _viewport;
    if (v == null || v.isEmpty) return;
    final l = _lienzo(v);
    final c = _plano(v);
    final rel = _pinDe(e);
    final punto = Offset(
      (l.width - c.width) / 2 + rel.dx * c.width,
      (l.height - c.height) / 2 + rel.dy * c.height,
    );
    const s = _escalaEnfoque;
    final tx = (v.width / 2 - s * punto.dx).clamp(v.width - s * l.width, 0.0);
    final ty = (v.height / 2 - s * punto.dy).clamp(v.height - s * l.height, 0.0);
    _animarA(Matrix4.diagonal3Values(s, s, 1)..setTranslationRaw(tx, ty, 0));
  }

  // ------------------------------------------------------------- acciones
  void _seleccionar(Edificio e) {
    final quitar = _seleccionadoId == e.id && !_modoEdicion;
    setState(() {
      final nuevo = quitar ? null : e.id;
      if (nuevo != _seleccionadoId) {
        // Si es el edificio buscado se usa su piso; si no, la planta baja.
        _piso = nuevo == null
            ? null
            : nuevo == _ubicacion?.edificioId
                ? (_ubicacion?.piso ?? 0)
                : 0;
      }
      _seleccionadoId = nuevo;
    });
    _actualizarPulso();
    if (!quitar && !_modoEdicion) _enfocar(e);
  }

  void _alternarEdicion() {
    setState(() => _editando = !_editando);
    _actualizarPulso();
  }

  /// Convierte el toque (coordenadas del contenido, ya sin la transformación
  /// del InteractiveViewer) a coordenadas relativas 0..1 y las guarda.
  Future<void> _moverA(Edificio? edificio, Offset local, Size tam) async {
    if (edificio == null) {
      Avisos.info(context, 'Primero elige el edificio que quieres mover.');
      return;
    }
    if (tam.isEmpty) return;
    final x = (local.dx / tam.width).clamp(0.0, 1.0);
    final y = (local.dy / tam.height).clamp(0.0, 1.0);
    await Avisos.ejecutar(
      context,
      () => ref.read(moderacionViewModelProvider).moverEdificio(edificio, x, y),
      exito: 'Ubicación actualizada',
    );
  }

  // ------------------------------------------------------------- vista
  @override
  Widget build(BuildContext context) {
    _esModerador = ref.watch(sesionProvider).value?.rol == Rol.moderador;
    final catalogo = ref.watch(catalogoProvider);
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.titulo ?? 'Croquis de ESCOM'),
        actions: [
          IconButton(
            tooltip: 'Restablecer zoom',
            onPressed: _restablecerZoom,
            icon: const Icon(Icons.zoom_out_map),
          ),
          if (_esModerador)
            IconButton(
              tooltip: _editando ? 'Terminar edición de coordenadas' : 'Editar coordenadas',
              isSelected: _editando,
              onPressed: _alternarEdicion,
              icon: const Icon(Icons.edit_location_alt_outlined),
              selectedIcon: const Icon(Icons.edit_location_alt),
            ),
        ],
      ),
      body: AsyncVista(
        valor: catalogo,
        reintentar: () => ref.invalidate(catalogoProvider),
        datos: (cat) => _cuerpo(_edificios(cat.edificios)),
      ),
    );
  }

  /// Edificios del catálogo completados con los del plano (si el backend aún
  /// no los tiene, se usan los valores por defecto del plano).
  static List<Edificio> _edificios(List<Edificio> catalogo) => [
        for (final z in PlanoEscom.zonas.where((z) => z.seleccionable))
          catalogo.where((e) => e.id == z.edificioId).firstOrNull ??
              Edificio(id: z.edificioId!, nombre: z.nombre, x: z.rect.center.dx, y: z.rect.center.dy, pisos: z.pisos),
        ...catalogo.where((e) => PlanoEscom.zonaDeEdificio(e.id) == null),
      ];

  /// Posición del pin: la que fijó el Moderador si cae dentro del edificio;
  /// si no, el centro del edificio en el plano.
  static Offset _pinDe(Edificio e) {
    final zona = PlanoEscom.zonaDeEdificio(e.id);
    final guardado = Offset(e.x, e.y);
    if (zona == null || zona.rect.inflate(.02).contains(guardado)) return guardado;
    return zona.rect.center;
  }

  Widget _cuerpo(List<Edificio> edificios) {
    final lista = [...edificios]..sort((a, b) => a.nombre.compareTo(b.nombre));
    final seleccionado = lista.where((e) => e.id == _seleccionadoId).firstOrNull;
    return LayoutBuilder(builder: (context, c) {
      final mapa = _mapa(lista, seleccionado);
      final panel = _panel(lista, seleccionado);
      if (c.maxWidth >= 720) {
        return Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Expanded(child: mapa),
          const VerticalDivider(width: 1),
          SizedBox(
            width: 360,
            child: SingleChildScrollView(
              padding: const EdgeInsets.only(bottom: 16),
              child: SafeArea(left: false, child: panel),
            ),
          ),
        ]);
      }
      // En vertical el plano usa un alto cómodo y se desplaza de lado.
      final altoMapa = math.min(c.maxHeight * .6, math.max(c.maxWidth / _proporcion, 340.0));
      return Column(children: [
        SizedBox(height: altoMapa, child: mapa),
        const Divider(height: 1),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.only(bottom: 8),
            child: SafeArea(top: false, child: panel),
          ),
        ),
      ]);
    });
  }

  Widget _mapa(List<Edificio> edificios, Edificio? seleccionado) => LayoutBuilder(
        builder: (context, c) {
          final v = c.biggest;
          final cambio = _viewport != v;
          _viewport = v;
          if (_enfoqueInicialPendiente || cambio) {
            final primera = _enfoqueInicialPendiente;
            _enfoqueInicialPendiente = false;
            final destino = edificios.where((e) => e.id == _seleccionadoId).firstOrNull;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (!mounted) return;
              _transformacion.value = _vistaCentrada();
              if (destino != null && primera) _enfocar(destino);
            });
          }
          final lienzo = _lienzo(v);
          final plano = _plano(v);
          return ColoredBox(
            color: context.colors.surfaceContainerLowest,
            child: Semantics(
              container: true,
              label: 'Croquis de ESCOM. Pellizca para acercar y arrastra para desplazarte.',
              child: InteractiveViewer(
                transformationController: _transformacion,
                constrained: false,
                minScale: math.min(1, v.width / lienzo.width),
                maxScale: 5,
                onInteractionStart: (_) => _zoom.stop(),
                child: SizedBox.fromSize(
                  size: lienzo,
                  child: Center(
                    child: SizedBox.fromSize(
                      size: plano,
                      child: _contenidoMapa(edificios, seleccionado, plano),
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      );

  /// Plano vectorial. El GestureDetector está dentro del contenido escalado,
  /// por lo que `localPosition` ya viene en coordenadas del plano.
  Widget _contenidoMapa(List<Edificio> edificios, Edificio? seleccionado, Size tam) {
    void tocarZona(ZonaPlano z) {
      final e = edificios.where((e) => e.id == z.edificioId).firstOrNull;
      if (e != null) _seleccionar(e);
    }

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapUp: (d) {
        if (tam.isEmpty) return;
        if (_modoEdicion) {
          _moverA(seleccionado, d.localPosition, tam);
          return;
        }
        final zona = PlanoEscom.zonaEn(Offset(d.localPosition.dx / tam.width, d.localPosition.dy / tam.height));
        if (zona != null) tocarZona(zona);
      },
      child: CustomPaint(
        size: tam,
        painter: PlanoEscomPainter(
          colores: ColoresPlano.de(context),
          estiloBase: context.textos.labelMedium ?? const TextStyle(),
          seleccionadoId: seleccionado?.id,
          pin: seleccionado == null ? null : _pinDe(seleccionado),
          pulso: _pulso,
          alTocarZona: _modoEdicion ? null : tocarZona,
        ),
      ),
    );
  }

  Widget _panel(List<Edificio> edificios, Edificio? seleccionado) {
    final texto = widget.ubicacion?.trim() ?? '';
    final destino = edificios.where((e) => e.id == _ubicacion?.edificioId).firstOrNull;
    final noUbicado = texto.isNotEmpty && destino == null;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (noUbicado) _avisoNoUbicado(texto),
        if (_modoEdicion) _avisoEdicion(seleccionado),
        if (edificios.isEmpty)
          Padding(
            padding: const EdgeInsets.all(16),
            child: Text(
              'Aún no hay edificios registrados en el croquis.',
              style: context.textos.bodyMedium?.copyWith(color: context.colors.onSurfaceVariant),
            ),
          )
        else ...[
          TituloSeccion(_modoEdicion ? 'Edificio a mover' : 'Ir a un edificio'),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(children: [
              for (final e in edificios)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(e.nombre),
                    tooltip: _modoEdicion ? 'Mover ${e.nombre}' : 'Ir a ${e.nombre}',
                    selected: e.id == seleccionado?.id,
                    onSelected: (_) => _seleccionar(e),
                  ),
                ),
            ]),
          ),
        ],
        if (seleccionado != null) _tarjeta(seleccionado, destino),
      ],
    );
  }

  Widget _avisoNoUbicado(String texto) => Card(
        margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
        color: context.colors.secondaryContainer,
        child: ListTile(
          iconColor: context.colors.onSecondaryContainer,
          textColor: context.colors.onSecondaryContainer,
          leading: const Icon(Icons.wrong_location_outlined),
          title: Text('No pudimos ubicar “$texto” en el croquis'),
          subtitle: const Text(
            'Revisa el código del salón (ej. 1203 = Edificio 1, piso 2, salón 03) '
            'o elige un edificio de la lista.',
          ),
        ),
      );

  Widget _avisoEdicion(Edificio? seleccionado) => Card(
        margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
        color: context.colors.tertiaryContainer,
        child: ListTile(
          iconColor: context.colors.onTertiaryContainer,
          textColor: context.colors.onTertiaryContainer,
          leading: const Icon(Icons.edit_location_alt),
          title: const Text('Editando coordenadas'),
          subtitle: Text(seleccionado == null
              ? 'Elige un edificio y luego toca su nueva posición en el mapa.'
              : 'Toca el mapa donde está “${seleccionado.nombre}”. '
                  'Acerca el mapa para mayor precisión.'),
        ),
      );

  Widget _tarjeta(Edificio e, Edificio? destino) {
    final u = _ubicacion;
    final esDestino = destino != null && destino.id == e.id;
    final piso = _piso;
    final pisoValido = piso != null && piso >= 0 && piso < e.pisos ? piso : null;
    final secundario = context.textos.bodySmall?.copyWith(color: context.colors.onSurfaceVariant);
    return Card(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(esDestino ? Icons.place : Icons.apartment, color: context.colors.primary),
            const SizedBox(width: 12),
            Expanded(child: Text(e.nombre, style: context.textos.titleMedium)),
          ]),
          if (u != null && esDestino) ...[
            const SizedBox(height: 12),
            if (u.piso != null) _Dato(icono: Icons.stairs_outlined, etiqueta: 'Piso', valor: u.nombrePiso),
            if (u.salon case final salon?)
              _Dato(icono: Icons.meeting_room_outlined, etiqueta: 'Salón', valor: salon),
            _Dato(icono: Icons.short_text, etiqueta: 'Ubicación indicada', valor: u.original),
          ],
          if (e.pisos > 0) ...[
            const SizedBox(height: 16),
            Text('Piso', style: context.textos.labelLarge),
            const SizedBox(height: 8),
            SegmentedButton<int>(
              segments: [
                for (var p = 0; p < e.pisos; p++)
                  ButtonSegment(value: p, label: Text(p == 0 ? 'PB' : '$p'), tooltip: UbicacionEscom.nombreDePiso(p)),
              ],
              selected: pisoValido == null ? <int>{} : {pisoValido},
              emptySelectionAllowed: true,
              onSelectionChanged: (s) => setState(() => _piso = s.firstOrNull),
            ),
            const SizedBox(height: 8),
            Semantics(
              liveRegion: true,
              child: Text(
                'Piso seleccionado: ${pisoValido == null ? 'ninguno' : UbicacionEscom.nombreDePiso(pisoValido)}',
                style: context.textos.bodyMedium,
              ),
            ),
            if (_plantaDe(context, e, esDestino ? u : null, pisoValido) case final planta?) ...[
              const SizedBox(height: 12),
              planta,
            ],
          ],
          if (_modoEdicion) ...[
            const SizedBox(height: 12),
            Text(
              'Coordenadas actuales: x ${e.x.toStringAsFixed(3)} · y ${e.y.toStringAsFixed(3)}',
              style: secundario,
            ),
          ],
          if (u != null && destino != null && !esDestino && !_modoEdicion) ...[
            const SizedBox(height: 8),
            TextButton.icon(
              onPressed: () => _seleccionar(destino),
              icon: const Icon(Icons.undo),
              label: Text('Volver a ${u.original}'),
            ),
          ],
        ]),
      ),
    );
  }
}

/// Planta esquemática del piso con el salón (o laboratorio) resaltado.
Widget? _plantaDe(BuildContext context, Edificio e, UbicacionEscom? destino, int? piso) {
  final zona = PlanoEscom.zonaDeEdificio(e.id);
  if (zona == null || !(zona.tieneSalones || zona.tieneLaboratorios)) return null;
  if (zona.tieneSalones && piso == null) return null;
  int? resaltado;
  if (destino != null) {
    if (zona.tieneLaboratorios) {
      final n = RegExp(r'lab\D*(\d+)', caseSensitive: false).firstMatch(destino.original)?.group(1);
      resaltado = int.tryParse(n ?? '');
    } else if (destino.piso == piso) {
      resaltado = int.tryParse(destino.salon ?? '');
    }
  }
  final titulo = zona.tieneLaboratorios
      ? 'Laboratorios · distribución ilustrativa'
      : '${UbicacionEscom.nombreDePiso(piso)} · distribución ilustrativa';
  final descripcion = resaltado == null
      ? titulo
      : '$titulo. ${zona.tieneLaboratorios ? 'Laboratorio' : 'Salón'} $resaltado resaltado.';
  return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    Text(titulo, style: context.textos.labelLarge),
    const SizedBox(height: 8),
    Semantics(
      label: descripcion,
      image: true,
      child: AspectRatio(
        aspectRatio: zona.tieneLaboratorios ? 2.2 : 3,
        child: CustomPaint(
          painter: PlantaPisoPainter(
            colores: ColoresPlano.de(context),
            estiloBase: context.textos.labelMedium ?? const TextStyle(),
            laboratorios: zona.tieneLaboratorios,
            resaltado: resaltado,
          ),
        ),
      ),
    ),
  ]);
}

/// Renglón "Etiqueta: valor" con icono, para la tarjeta del edificio.
class _Dato extends StatelessWidget {
  final IconData icono;
  final String etiqueta;
  final String valor;

  const _Dato({required this.icono, required this.etiqueta, required this.valor});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icono, size: 20, color: context.colors.onSurfaceVariant),
          const SizedBox(width: 8),
          Expanded(
            child: Text.rich(
              TextSpan(children: [
                TextSpan(text: '$etiqueta: ', style: const TextStyle(fontWeight: FontWeight.w600)),
                TextSpan(text: valor),
              ]),
              style: context.textos.bodyMedium,
            ),
          ),
        ]),
      );
}
