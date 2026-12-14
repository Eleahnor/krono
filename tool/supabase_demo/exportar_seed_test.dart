import 'dart:convert';
import 'dart:io';

import 'package:escomeet/data/seed/seed_data.dart';
import 'package:flutter_test/flutter_test.dart';

/// Exporta los datos de demostración a JSON para cargarlos en Supabase.
/// Lo usa `cargar_demo.py`; no forma parte de las pruebas normales.
void main() {
  final salida = Platform.environment['SALIDA'];
  test('exportar datos demo', () {
    final ahora = DateTime.now();
    final datos = <String, List<Map<String, dynamic>>>{
      'perfiles': [for (final u in SeedData.usuarios) u.toJson()],
      'materias': [for (final m in SeedData.materias) m.toJson()],
      'edificios': [for (final e in SeedData.edificios) e.toJson()],
      'grupos': [for (final g in SeedData.grupos) g.toJson()],
      'clases': [for (final c in SeedData.clases) c.toJson()],
      'inscripciones': [for (final i in SeedData.inscripciones) i.toJson()],
      'listas_grupo': [for (final a in SeedData.listas) a.toJson()],
      'franjas': [for (final f in SeedData.franjas) f.toJson()],
      'trabajos_terminales': [for (final t in SeedData.trabajosTerminales) t.toJson()],
      'amistades': [for (final a in SeedData.amistades) a.toJson()],
      'equipos': [for (final e in SeedData.equipos) e.toJson()],
      'citas': [for (final c in SeedData.citas(ahora)) c.toJson()],
    };
    File(salida!).writeAsStringSync(jsonEncode(datos));
  }, skip: salida == null ? 'Solo se ejecuta desde cargar_demo.py' : null);
}
