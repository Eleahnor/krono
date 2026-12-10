import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:xml/xml.dart';

import '../../core/errors/app_exception.dart';

/// Lector mínimo de hojas de cálculo Excel `.xlsx` (RF-09, RF-13).
///
/// Un `.xlsx` es un ZIP con XML (Office Open XML). Solo se leen los valores
/// de la primera hoja con datos: textos (compartidos o en línea), números,
/// booleanos y el último resultado de las fórmulas. No se interpretan
/// formatos, fechas ni celdas combinadas, que las importaciones no necesitan.
class LectorXlsx {
  const LectorXlsx._();

  static List<List<String>> leer(Uint8List bytes) {
    final Archive zip;
    try {
      zip = ZipDecoder().decodeBytes(bytes);
    } catch (_) {
      throw const AppException('El archivo no es un .xlsx válido. Guárdalo de nuevo desde Excel.');
    }
    final compartidos = _textosCompartidos(zip);
    for (final ruta in _hojas(zip)) {
      final xml = _xml(zip, ruta);
      if (xml == null) continue;
      final filas = _filas(xml, compartidos);
      if (filas.any((f) => f.any((c) => c.isNotEmpty))) return filas;
    }
    throw const AppException('El libro de Excel no tiene datos.');
  }

  // ------------------------------------------------------------------ hojas
  /// Rutas de las hojas en el orden del libro (workbook.xml + relaciones).
  static List<String> _hojas(Archive zip) {
    final rutas = <String>[];
    final libro = _xml(zip, 'xl/workbook.xml');
    final rels = _xml(zip, 'xl/_rels/workbook.xml.rels');
    if (libro != null && rels != null) {
      final destinos = {
        for (final r in _elementos(rels, 'Relationship'))
          r.getAttribute('Id'): r.getAttribute('Target'),
      };
      for (final hoja in _elementos(libro, 'sheet')) {
        final id = hoja.attributes
            .where((a) => a.name.local == 'id' && a.name.prefix != null)
            .firstOrNull
            ?.value;
        final destino = destinos[id];
        if (destino == null) continue;
        rutas.add(destino.startsWith('/') ? destino.substring(1) : 'xl/$destino');
      }
    }
    // Respaldo: archivos sheetN.xml en orden numérico.
    final sueltas = zip.files
        .map((f) => f.name)
        .where((n) => RegExp(r'^xl/worksheets/sheet\d+\.xml$').hasMatch(n))
        .toList()
      ..sort((a, b) => _numero(a).compareTo(_numero(b)));
    return [...rutas, ...sueltas.where((s) => !rutas.contains(s))];
  }

  static int _numero(String ruta) =>
      int.tryParse(RegExp(r'(\d+)\.xml$').firstMatch(ruta)?.group(1) ?? '') ?? 0;

  static List<String> _textosCompartidos(Archive zip) {
    final xml = _xml(zip, 'xl/sharedStrings.xml');
    if (xml == null) return const [];
    return [for (final si in _elementos(xml, 'si')) _texto(si)];
  }

  // ------------------------------------------------------------------ celdas
  static List<List<String>> _filas(XmlDocument hoja, List<String> compartidos) {
    final filas = <List<String>>[];
    for (final fila in _elementos(hoja, 'row')) {
      final numero = int.tryParse(fila.getAttribute('r') ?? '') ?? filas.length + 1;
      while (filas.length < numero - 1) {
        filas.add(<String>[]); // filas vacías intermedias
      }
      final celdas = <String>[];
      for (final c in fila.childElements.where((e) => e.localName == 'c')) {
        final columna = _columna(c.getAttribute('r')) ?? celdas.length;
        while (celdas.length < columna) {
          celdas.add('');
        }
        celdas.add(_valor(c, compartidos));
      }
      filas.add(celdas);
    }
    return filas;
  }

  /// "C12" → 2 (base cero).
  static int? _columna(String? referencia) {
    final letras = RegExp(r'^[A-Z]+').firstMatch(referencia ?? '')?.group(0);
    if (letras == null) return null;
    var n = 0;
    for (final u in letras.codeUnits) {
      n = n * 26 + (u - 64);
    }
    return n - 1;
  }

  static String _valor(XmlElement c, List<String> compartidos) {
    final tipo = c.getAttribute('t');
    final v = c.childElements.where((e) => e.localName == 'v').firstOrNull?.innerText ?? '';
    return switch (tipo) {
      's' => switch (int.tryParse(v)) {
          final i? when i >= 0 && i < compartidos.length => compartidos[i],
          _ => '',
        },
      'inlineStr' => c.childElements.where((e) => e.localName == 'is').map(_texto).join(),
      'b' => v == '1' ? 'VERDADERO' : 'FALSO',
      'str' || 'e' || 'd' => v.trim(),
      _ => _numeroComoTexto(v),
    }.trim();
  }

  /// Excel guarda boletas y números de empleado como números: 2023630001,
  /// "2023630001.0" o "2.023630001E9" deben volver a ser "2023630001".
  static String _numeroComoTexto(String v) {
    final texto = v.trim();
    if (texto.isEmpty || RegExp(r'^-?\d+$').hasMatch(texto)) return texto;
    final d = double.tryParse(texto);
    if (d == null) return texto;
    if (d == d.truncateToDouble() && d.abs() < 1e15) return d.toInt().toString();
    return texto;
  }

  /// Texto de un elemento `si`/`is`: une las corridas `t`, sin la guía
  /// fonética (`rPh`).
  static String _texto(XmlElement e) => e.descendantElements
      .where((t) => t.localName == 't' && t.parentElement?.localName != 'rPh')
      .map((t) => t.innerText)
      .join();

  // -------------------------------------------------------------------- xml
  static XmlDocument? _xml(Archive zip, String ruta) {
    final archivo = zip.findFile(ruta);
    if (archivo == null) return null;
    try {
      return XmlDocument.parse(utf8.decode(archivo.content, allowMalformed: true));
    } catch (_) {
      return null;
    }
  }

  static Iterable<XmlElement> _elementos(XmlDocument doc, String nombre) =>
      doc.descendantElements.where((e) => e.localName == nombre);
}
