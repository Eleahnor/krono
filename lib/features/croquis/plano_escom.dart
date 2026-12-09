import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';

import '../../core/theme/app_theme.dart';

/// Tipo de zona del campus; define el color con que se dibuja.
enum TipoZona { edificio, laboratorio, gobierno, auditorio, verde, deportiva, estudio, servicio, explanada }

/// Zona del plano de ESCOM con su rectángulo en coordenadas relativas (0..1).
class ZonaPlano {
  final String id;
  final String nombre;
  final TipoZona tipo;
  final Rect rect;

  /// Id del [Edificio] del catálogo al que corresponde (si es seleccionable).
  final String? edificioId;

  /// Niveles del edificio (0 = planta baja).
  final int pisos;

  const ZonaPlano(this.id, this.nombre, this.tipo, this.rect, {this.edificioId, this.pisos = 1});

  bool get seleccionable => edificioId != null;
  bool get tieneSalones => tipo == TipoZona.edificio;
  bool get tieneLaboratorios => tipo == TipoZona.laboratorio;
}

/// Plano vectorial de ESCOM (RF-11).
///
/// Las proporciones se tomaron del croquis oficial, pero el plano se dibuja
/// en la app con `CustomPainter` (sesión F10): escala sin pixelarse, respeta
/// el tema claro/oscuro y no ocupa espacio como imagen (RNF-14).
class PlanoEscom {
  const PlanoEscom._();

  // Medidas de referencia del croquis oficial (unidades arbitrarias).
  static const _x0 = 66.0, _y0 = 262.0, _ancho = 2442.0, _alto = 1006.0;
  static const proporcion = _ancho / _alto;

  static Rect _r(double l, double t, double r, double b) =>
      Rect.fromLTRB((l - _x0) / _ancho, (t - _y0) / _alto, (r - _x0) / _ancho, (b - _y0) / _alto);

  static final zonas = <ZonaPlano>[
    ZonaPlano('CAF', 'Cafetería', TipoZona.servicio, _r(96, 290, 312, 453), edificioId: 'CAF'),
    ZonaPlano('V1', 'Áreas verdes', TipoZona.verde, _r(336, 290, 1762, 453)),
    ZonaPlano('BC1', 'Café', TipoZona.servicio, _r(1795, 365, 1872, 453)),
    ZonaPlano('D1', 'Área deportiva', TipoZona.deportiva, _r(1909, 290, 2474, 453)),
    ZonaPlano('D2', 'Área deportiva', TipoZona.deportiva, _r(192, 489, 478, 657)),
    ZonaPlano('E3', 'Edificio 3', TipoZona.edificio, _r(562, 492, 1155, 655), edificioId: 'E3', pisos: 3),
    ZonaPlano('E1', 'Edificio 1', TipoZona.edificio, _r(1173, 492, 1766, 655), edificioId: 'E1', pisos: 3),
    ZonaPlano('AE1', 'Área de estudio', TipoZona.estudio, _r(1804, 492, 2393, 655)),
    ZonaPlano('PAP', 'Papelería', TipoZona.servicio, _r(95, 676, 182, 728)),
    ZonaPlano('E5', 'Edificio 5', TipoZona.edificio, _r(95, 735, 708, 967), edificioId: 'E5', pisos: 3),
    ZonaPlano('LAB', 'Edificio de Laboratorios', TipoZona.laboratorio, _r(714, 735, 1328, 967),
        edificioId: 'LAB', pisos: 3),
    ZonaPlano('EXP', 'Explanada', TipoZona.explanada, _r(1345, 735, 1715, 967)),
    ZonaPlano('GOB', 'Edificio de Gobierno', TipoZona.gobierno, _r(1730, 690, 2110, 1010),
        edificioId: 'GOB', pisos: 2),
    ZonaPlano('AUD', 'Auditorio', TipoZona.auditorio, _r(2116, 746, 2352, 955), edificioId: 'AUD'),
    ZonaPlano('V2', '', TipoZona.verde, _r(2398, 690, 2505, 1010)),
    ZonaPlano('BC2', 'Café', TipoZona.servicio, _r(95, 974, 182, 1030)),
    ZonaPlano('AE2', 'Área de estudio', TipoZona.estudio, _r(92, 1043, 511, 1207)),
    ZonaPlano('E4', 'Edificio 4', TipoZona.edificio, _r(561, 1043, 1155, 1207), edificioId: 'E4', pisos: 3),
    ZonaPlano('E2', 'Edificio 2', TipoZona.edificio, _r(1172, 1043, 1765, 1207), edificioId: 'E2', pisos: 3),
    ZonaPlano('V3', 'Áreas verdes', TipoZona.verde, _r(1942, 1043, 2352, 1207)),
  ];

  /// Pasillos techados que unen los edificios.
  static final pasillos = <Rect>[
    _r(688, 655, 708, 735),
    _r(1153, 655, 1173, 735),
    _r(688, 967, 708, 1043),
    _r(1153, 967, 1173, 1043),
  ];

  /// Acceso al campus (borde inferior).
  static final entrada = _r(1790, 1250, 1840, 1268).center;
  static final salida = _r(1860, 1250, 1910, 1268).center;
  static final puerta = _r(1775, 1240, 1930, 1268);

  static ZonaPlano? zonaDeEdificio(String? edificioId) =>
      zonas.where((z) => z.edificioId == edificioId).firstOrNull;

  /// Zona seleccionable bajo un punto relativo (para toques).
  static ZonaPlano? zonaEn(Offset relativo) =>
      zonas.where((z) => z.seleccionable && z.rect.inflate(.01).contains(relativo)).firstOrNull;
}

/// Colores del plano derivados del tema (sin colores fijos en la vista).
class ColoresPlano {
  final ColorScheme cs;
  final EscomeetPalette p;

  const ColoresPlano(this.cs, this.p);

  factory ColoresPlano.de(BuildContext context) => ColoresPlano(context.colors, context.palette);

  (Color fondo, Color texto) deZona(TipoZona t) => switch (t) {
        TipoZona.edificio => (cs.primaryContainer, cs.onPrimaryContainer),
        TipoZona.laboratorio => (cs.tertiaryContainer, cs.onTertiaryContainer),
        TipoZona.gobierno => (cs.secondaryContainer, cs.onSecondaryContainer),
        TipoZona.auditorio => (cs.surfaceContainerHighest, cs.onSurfaceVariant),
        TipoZona.verde => (p.exito.withValues(alpha: .20), p.exito),
        TipoZona.deportiva => (p.exito.withValues(alpha: .32), p.exito),
        TipoZona.estudio => (p.reagendada.withValues(alpha: .18), p.reagendada),
        TipoZona.servicio => (p.advertencia.withValues(alpha: .20), p.advertencia),
        TipoZona.explanada => (cs.surfaceContainerLow, cs.onSurfaceVariant),
      };
}

/// Dibuja texto centrado en [rect]. Lo reduce hasta que cada palabra quepa
/// completa (nunca parte una palabra); si ni así cabe, no lo dibuja.
void _texto(
  Canvas canvas,
  String texto,
  Rect rect,
  TextStyle estilo, {
  int maxLineas = 2,
}) {
  if (texto.isEmpty) return;
  const minimo = 6.0;
  final palabras = texto.split(' ');
  final anchoUtil = math.max(0.0, rect.width - 4);
  double anchoPalabraMasLarga(double tam) => palabras
      .map((p) => (TextPainter(
            text: TextSpan(text: p, style: estilo.copyWith(fontSize: tam)),
            textDirection: TextDirection.ltr,
          )..layout())
              .width)
      .reduce(math.max);

  var tam = estilo.fontSize ?? 12;
  while (tam > minimo && anchoPalabraMasLarga(tam) > anchoUtil) {
    tam -= .5;
  }
  TextPainter tp;
  while (true) {
    tp = TextPainter(
      text: TextSpan(text: texto, style: estilo.copyWith(fontSize: tam)),
      textAlign: TextAlign.center,
      textDirection: TextDirection.ltr,
      maxLines: maxLineas,
    )..layout(maxWidth: anchoUtil);
    final cabe = !tp.didExceedMaxLines && tp.height <= rect.height && anchoPalabraMasLarga(tam) <= anchoUtil;
    if (cabe) break;
    if (tam <= minimo) return; // demasiado pequeño: se omite la etiqueta
    tam -= .5;
  }
  tp.paint(canvas, rect.center - Offset(tp.width / 2, tp.height / 2));
}

/// Plano del campus con edificio seleccionado y pin de ubicación.
class PlanoEscomPainter extends CustomPainter {
  final ColoresPlano colores;
  final String? seleccionadoId;
  final Offset? pin;
  final Animation<double>? pulso;
  final TextStyle estiloBase;
  final void Function(ZonaPlano zona)? alTocarZona;

  PlanoEscomPainter({
    required this.colores,
    required this.estiloBase,
    this.seleccionadoId,
    this.pin,
    this.pulso,
    this.alTocarZona,
  }) : super(repaint: pulso);

  @override
  void paint(Canvas canvas, Size size) {
    final cs = colores.cs;
    final w = size.width;
    final radio = Radius.circular(w * .008);
    Rect escalar(Rect r) => Rect.fromLTRB(r.left * w, r.top * size.height, r.right * w, r.bottom * size.height);

    // Terreno y caminos.
    final terreno = RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(w * .015));
    canvas.drawRRect(terreno, Paint()..color = cs.surfaceContainer);
    canvas.drawRRect(
      terreno.deflate(1),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1.5, w * .004)
        ..color = cs.outline,
    );
    // Hueco de la entrada en la barda.
    final puerta = escalar(PlanoEscom.puerta);
    canvas.drawRect(
      Rect.fromLTRB(puerta.left, size.height - w * .008, puerta.right, size.height),
      Paint()..color = cs.surfaceContainer,
    );

    // Pasillos techados.
    final pasillo = Paint()..color = cs.outline;
    for (final r in PlanoEscom.pasillos) {
      canvas.drawRRect(RRect.fromRectAndRadius(escalar(r), Radius.circular(w * .002)), pasillo);
    }

    // Zonas.
    for (final z in PlanoEscom.zonas) {
      final r = escalar(z.rect);
      final seleccionada = z.id == seleccionadoId || (z.edificioId != null && z.edificioId == seleccionadoId);
      var (fondo, texto) = colores.deZona(z.tipo);
      if (seleccionada) (fondo, texto) = (cs.primary, cs.onPrimary);
      final rr = RRect.fromRectAndRadius(r, radio);
      if (seleccionada) {
        canvas.drawRRect(
          rr.shift(Offset(0, w * .004)),
          Paint()
            ..color = cs.shadow.withValues(alpha: .25)
            ..maskFilter = MaskFilter.blur(BlurStyle.normal, w * .006),
        );
      }
      if (z.tipo == TipoZona.explanada) {
        _rayado(canvas, r, cs.outlineVariant);
      } else {
        canvas.drawRRect(rr, Paint()..color = fondo);
      }
      if (z.seleccionable) {
        canvas.drawRRect(
          rr,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = seleccionada ? w * .004 : w * .0015
            ..color = seleccionada ? cs.onSurface : texto.withValues(alpha: .5),
        );
      }
      // Escaleras de los edificios de aulas (franja central).
      if (z.tipo == TipoZona.edificio) _escaleras(canvas, r, texto.withValues(alpha: .35), w);

      final numero = RegExp(r'^Edificio (\d)$').firstMatch(z.nombre)?.group(1);
      if (numero != null) {
        final mitad = Rect.fromLTWH(r.left, r.top, r.width * .47, r.height);
        _texto(canvas, 'Edificio', Rect.fromLTWH(mitad.left, mitad.top + mitad.height * .12, mitad.width, mitad.height * .3),
            estiloBase.copyWith(color: texto, fontSize: w * .016, fontWeight: FontWeight.w500));
        _texto(canvas, numero, Rect.fromLTWH(mitad.left, mitad.top + mitad.height * .38, mitad.width, mitad.height * .55),
            estiloBase.copyWith(color: texto, fontSize: w * .045, fontWeight: FontWeight.w800), maxLineas: 1);
      } else {
        final grande = z.tipo == TipoZona.explanada;
        _texto(
          canvas,
          z.nombre,
          r.deflate(w * .004),
          estiloBase.copyWith(
            color: texto,
            fontSize: w * (grande ? .026 : .016),
            fontWeight: grande || z.seleccionable ? FontWeight.w700 : FontWeight.w500,
          ),
          maxLineas: grande ? 1 : 2,
        );
      }
    }

    // Entrada y salida.
    final estiloAcceso = estiloBase.copyWith(color: cs.onSurfaceVariant, fontSize: w * .012, fontWeight: FontWeight.w700);
    _texto(canvas, '↑ Entrada', Rect.fromCenter(center: Offset(PlanoEscom.entrada.dx * w, size.height - w * .012), width: w * .07, height: w * .02), estiloAcceso, maxLineas: 1);
    _texto(canvas, 'Salida ↓', Rect.fromCenter(center: Offset(PlanoEscom.salida.dx * w + w * .02, size.height - w * .012), width: w * .07, height: w * .02), estiloAcceso, maxLineas: 1);

    // Pin de la ubicación buscada.
    final p = pin;
    if (p != null) _pin(canvas, Offset(p.dx * w, p.dy * size.height), w * .022, cs);
  }

  void _rayado(Canvas canvas, Rect r, Color color) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1;
    canvas.save();
    canvas.clipRect(r);
    for (var x = r.left - r.height; x < r.right; x += r.width * .04) {
      canvas.drawLine(Offset(x, r.bottom), Offset(x + r.height, r.top), paint);
    }
    canvas.restore();
  }

  void _escaleras(Canvas canvas, Rect r, Color color, double w) {
    final franja = Rect.fromLTWH(r.left + r.width * .48, r.top + r.height * .04, r.width * .04, r.height * .92);
    final paint = Paint()
      ..color = color
      ..strokeWidth = math.max(1, w * .0012);
    for (var y = franja.top; y <= franja.bottom; y += franja.height / 9) {
      canvas.drawLine(Offset(franja.left, y), Offset(franja.right, y), paint);
    }
  }

  void _pin(Canvas canvas, Offset punta, double tam, ColorScheme cs) {
    final v = pulso?.value ?? 0;
    // Halo pulsante en la punta.
    canvas.drawCircle(
      punta,
      tam * (.6 + 1.6 * v),
      Paint()..color = cs.primary.withValues(alpha: .35 * (1 - v)),
    );
    final centro = punta - Offset(0, tam * 1.35);
    final gota = Path()
      ..moveTo(punta.dx, punta.dy)
      ..quadraticBezierTo(centro.dx - tam * 1.05, centro.dy + tam * .45, centro.dx - tam * .9, centro.dy)
      ..arcTo(Rect.fromCircle(center: centro, radius: tam * .9), math.pi, math.pi, false)
      ..quadraticBezierTo(centro.dx + tam * 1.05, centro.dy + tam * .45, punta.dx, punta.dy)
      ..close();
    canvas.drawShadow(gota, cs.shadow, tam * .3, false);
    canvas.drawPath(gota, Paint()..color = cs.error);
    canvas.drawCircle(centro, tam * .38, Paint()..color = cs.onError);
  }

  @override
  bool shouldRepaint(PlanoEscomPainter oldDelegate) =>
      oldDelegate.seleccionadoId != seleccionadoId ||
      oldDelegate.pin != pin ||
      oldDelegate.colores.cs != colores.cs ||
      oldDelegate.estiloBase != estiloBase;

  /// Cada edificio es un nodo accesible que se puede activar (RNF-06).
  @override
  SemanticsBuilderCallback get semanticsBuilder => (size) => [
        for (final z in PlanoEscom.zonas.where((z) => z.seleccionable))
          CustomPainterSemantics(
            rect: Rect.fromLTRB(
              z.rect.left * size.width,
              z.rect.top * size.height,
              z.rect.right * size.width,
              z.rect.bottom * size.height,
            ),
            properties: SemanticsProperties(
              label: z.nombre,
              button: true,
              selected: z.edificioId == seleccionadoId,
              textDirection: TextDirection.ltr,
              onTap: alTocarZona == null ? null : () => alTocarZona!(z),
            ),
          ),
      ];

  @override
  bool shouldRebuildSemantics(PlanoEscomPainter oldDelegate) => oldDelegate.seleccionadoId != seleccionadoId;
}

/// Planta esquemática de un piso: 20 salones (01-10 arriba, 11-20 abajo)
/// alrededor de un pasillo, o laboratorios en el edificio de Laboratorios.
///
/// La posición exacta de cada salón es ilustrativa: ESCOM no publica los
/// planos interiores. Basta con actualizar [PlantaPisoPainter] si se obtienen.
class PlantaPisoPainter extends CustomPainter {
  final ColoresPlano colores;
  final TextStyle estiloBase;
  final bool laboratorios;

  /// Número de salón o laboratorio a resaltar.
  final int? resaltado;

  PlantaPisoPainter({
    required this.colores,
    required this.estiloBase,
    this.laboratorios = false,
    this.resaltado,
  });

  int get _porFila => laboratorios ? math.max(4, ((resaltado ?? 0) + 1) ~/ 2) : 10;

  @override
  void paint(Canvas canvas, Size size) {
    final cs = colores.cs;
    final (fondoAula, textoAula) = colores.deZona(laboratorios ? TipoZona.laboratorio : TipoZona.edificio);
    final contorno = RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(12));
    canvas.drawRRect(contorno, Paint()..color = cs.surfaceContainerHigh);

    const margen = 6.0;
    final interior = (Offset.zero & size).deflate(margen);
    final altoPasillo = interior.height * .22;
    final altoFila = (interior.height - altoPasillo) / 2;
    final columnas = _porFila + 1; // +1 para las escaleras
    final anchoCol = interior.width / columnas;

    // Pasillo.
    final pasillo = Rect.fromLTWH(interior.left, interior.top + altoFila, interior.width, altoPasillo);
    canvas.drawRect(pasillo, Paint()..color = cs.surfaceContainerLowest);
    _texto(canvas, 'Pasillo', pasillo, estiloBase.copyWith(color: cs.onSurfaceVariant, fontSize: altoPasillo * .45),
        maxLineas: 1);

    // Escaleras (primera columna, ambas filas).
    final escalera = Rect.fromLTWH(interior.left, interior.top, anchoCol, interior.height).deflate(2);
    canvas.drawRRect(RRect.fromRectAndRadius(escalera, const Radius.circular(6)), Paint()..color = cs.outlineVariant);
    final linea = Paint()
      ..color = cs.onSurfaceVariant
      ..strokeWidth = 1;
    for (var y = escalera.top + 6; y < escalera.bottom - 4; y += escalera.height / 10) {
      canvas.drawLine(Offset(escalera.left + 4, y), Offset(escalera.right - 4, y), linea);
    }

    for (var i = 0; i < _porFila * 2; i++) {
      final fila = i < _porFila ? 0 : 1;
      final col = (i % _porFila) + 1;
      final numero = i + 1;
      final r = Rect.fromLTWH(
        interior.left + col * anchoCol,
        fila == 0 ? interior.top : interior.top + altoFila + altoPasillo,
        anchoCol,
        altoFila,
      ).deflate(2);
      final activo = numero == resaltado;
      final fondo = activo ? cs.primary : fondoAula;
      final texto = activo ? cs.onPrimary : textoAula;
      canvas.drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(6)), Paint()..color = fondo);
      if (activo) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(r.inflate(1.5), const Radius.circular(7)),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3
            ..color = cs.onSurface,
        );
      }
      final etiqueta = laboratorios ? 'L$numero' : numero.toString().padLeft(2, '0');
      _texto(canvas, etiqueta, r, estiloBase.copyWith(color: texto, fontSize: r.height * .32,
          fontWeight: activo ? FontWeight.w800 : FontWeight.w600), maxLineas: 1);
      // Puerta hacia el pasillo.
      final puertaY = fila == 0 ? r.bottom : r.top;
      canvas.drawLine(
        Offset(r.center.dx - r.width * .18, puertaY),
        Offset(r.center.dx + r.width * .18, puertaY),
        Paint()
          ..color = cs.surfaceContainerLowest
          ..strokeWidth = 3,
      );
    }
  }

  @override
  bool shouldRepaint(PlantaPisoPainter oldDelegate) =>
      oldDelegate.resaltado != resaltado ||
      oldDelegate.laboratorios != laboratorios ||
      oldDelegate.colores.cs != colores.cs;
}
