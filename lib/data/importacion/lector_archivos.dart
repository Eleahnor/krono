import 'dart:convert';
import 'dart:typed_data';

import 'package:csv/csv.dart';
import 'package:pdfrx/pdfrx.dart';

import '../../core/errors/app_exception.dart';
import 'lector_xlsx.dart';

/// Contenido de un archivo importado (RF-09, RF-13, RNF-13): una tabla
/// (CSV o Excel) o texto corrido (PDF).
sealed class ContenidoImportado {
  final String origen;
  const ContenidoImportado(this.origen);
}

class TablaImportada extends ContenidoImportado {
  final List<List<String>> filas;
  const TablaImportada(super.origen, this.filas);
}

class TextoImportado extends ContenidoImportado {
  final String texto;
  const TextoImportado(super.origen, this.texto);
}

/// Lee archivos elegidos por el usuario. Es infraestructura (paquetes de
/// CSV, ZIP/XML y PDFium); la interpretación de las filas vive en cada
/// ViewModel o regla de dominio.
class LectorArchivos {
  const LectorArchivos._();

  static const extensionesTabla = ['csv', 'xlsx'];
  static const extensionesLista = ['pdf', 'csv', 'xlsx'];

  static String extension(String nombre) {
    final i = nombre.lastIndexOf('.');
    return i < 0 ? '' : nombre.substring(i + 1).toLowerCase();
  }

  /// Abre un archivo según su extensión.
  static Future<ContenidoImportado> leer(Uint8List bytes, String nombre) async {
    switch (extension(nombre)) {
      case 'xlsx':
        return TablaImportada(nombre, LectorXlsx.leer(bytes));
      case 'csv':
      case 'txt':
        return TablaImportada(nombre, tablaDesdeTexto(decodificar(bytes)));
      case 'pdf':
        return TextoImportado(nombre, await textoDePdf(bytes));
      case 'xls':
        throw const AppException(
          'El formato .xls (Excel 97-2003) no es compatible. Guárdalo como .xlsx o .csv.',
        );
      default:
        throw AppException('Formato no compatible: .${extension(nombre)}');
    }
  }

  /// Excel suele guardar los CSV en UTF-8 (con BOM) o en Latin-1.
  static String decodificar(Uint8List bytes) {
    try {
      return utf8.decode(bytes);
    } on FormatException {
      return latin1.decode(bytes);
    }
  }

  /// CSV o texto copiado de una hoja de cálculo (separado por tabuladores);
  /// el separador se detecta solo.
  static List<List<String>> tablaDesdeTexto(String texto) {
    final limpio = texto.replaceFirst('﻿', '');
    return [
      for (final fila in csv.decode(limpio)) [for (final c in fila) c.toString().trim()],
    ];
  }

  /// Texto de todas las páginas de un PDF, una línea por renglón.
  static Future<String> textoDePdf(Uint8List bytes) async {
    PdfDocument? doc;
    try {
      await pdfrxFlutterInitialize();
      doc = await PdfDocument.openData(bytes, sourceName: 'lista-${bytes.length}');
      final paginas = <String>[];
      for (final pagina in doc.pages) {
        paginas.add(await pagina.loadSearchText(ensureLoaded: true) ?? '');
      }
      final texto = paginas.join('\n');
      if (texto.trim().isEmpty) {
        throw const AppException(
          'El PDF no tiene texto seleccionable (parece escaneado). Captura la lista a mano o usa un CSV.',
        );
      }
      return texto;
    } on AppException {
      rethrow;
    } on PdfPasswordException {
      throw const AppException('El PDF está protegido con contraseña.');
    } catch (_) {
      throw const AppException('No se pudo leer el PDF. Verifica que no esté dañado.');
    } finally {
      await doc?.dispose();
    }
  }
}
