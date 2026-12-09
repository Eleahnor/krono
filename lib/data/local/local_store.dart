import 'dart:convert';

import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

/// Cambio local que aún no se envía al servidor.
class CambioPendiente {
  final String coleccion;
  final String id;
  final Map<String, dynamic>? datos;
  final bool eliminado;

  const CambioPendiente({
    required this.coleccion,
    required this.id,
    required this.datos,
    required this.eliminado,
  });
}

/// Caché local offline-first (RF-22).
///
/// Cada registro se guarda como JSON dentro de su colección (tabla remota) con
/// una bandera `pendiente` para sincronizar al reconectar.
abstract class LocalStore {
  Future<List<Map<String, dynamic>>> todos(String coleccion);
  Future<Map<String, dynamic>?> porId(String coleccion, String id);
  Future<void> guardar(
    String coleccion,
    String id,
    Map<String, dynamic> datos, {
    bool pendiente = false,
  });
  Future<void> guardarVarios(
    String coleccion,
    Map<String, Map<String, dynamic>> datosPorId, {
    bool pendiente = false,
  });
  Future<void> eliminar(String coleccion, String id, {bool pendiente = false});

  /// Reemplaza la colección con lo que mandó el servidor, conservando los
  /// cambios locales que aún no se han subido.
  Future<void> reemplazarDesdeServidor(
    String coleccion,
    Map<String, Map<String, dynamic>> datosPorId,
  );
  Future<List<CambioPendiente>> pendientes();
  Future<void> marcarSincronizado(String coleccion, String id);
  Future<String?> meta(String clave);
  Future<void> guardarMeta(String clave, String valor);
  Future<void> borrarTodo();
}

/// Implementación con SQLite (sqflite), vista en la sesión F24.
class SqliteLocalStore implements LocalStore {
  final Database _db;

  SqliteLocalStore._(this._db);

  static Future<SqliteLocalStore> abrir({String nombre = 'escomeet.db'}) async {
    final ruta = p.join(await getDatabasesPath(), nombre);
    final db = await openDatabase(
      ruta,
      version: 1,
      onCreate: (db, _) async {
        await db.execute('''
          CREATE TABLE registros(
            coleccion TEXT NOT NULL,
            id TEXT NOT NULL,
            datos TEXT NOT NULL,
            pendiente INTEGER NOT NULL DEFAULT 0,
            eliminado INTEGER NOT NULL DEFAULT 0,
            actualizado INTEGER NOT NULL,
            PRIMARY KEY (coleccion, id)
          )''');
        await db.execute(
          'CREATE INDEX idx_registros_pendiente ON registros(pendiente)',
        );
        await db.execute(
          'CREATE TABLE meta(clave TEXT PRIMARY KEY, valor TEXT NOT NULL)',
        );
      },
    );
    return SqliteLocalStore._(db);
  }

  int get _ahora => DateTime.now().millisecondsSinceEpoch;

  @override
  Future<List<Map<String, dynamic>>> todos(String coleccion) async {
    final filas = await _db.query(
      'registros',
      columns: ['datos'],
      where: 'coleccion = ? AND eliminado = 0',
      whereArgs: [coleccion],
    );
    return filas
        .map((f) => jsonDecode(f['datos'] as String) as Map<String, dynamic>)
        .toList();
  }

  @override
  Future<Map<String, dynamic>?> porId(String coleccion, String id) async {
    final filas = await _db.query(
      'registros',
      columns: ['datos'],
      where: 'coleccion = ? AND id = ? AND eliminado = 0',
      whereArgs: [coleccion, id],
      limit: 1,
    );
    if (filas.isEmpty) return null;
    return jsonDecode(filas.first['datos'] as String) as Map<String, dynamic>;
  }

  @override
  Future<void> guardar(
    String coleccion,
    String id,
    Map<String, dynamic> datos, {
    bool pendiente = false,
  }) =>
      guardarVarios(coleccion, {id: datos}, pendiente: pendiente);

  @override
  Future<void> guardarVarios(
    String coleccion,
    Map<String, Map<String, dynamic>> datosPorId, {
    bool pendiente = false,
  }) async {
    final batch = _db.batch();
    datosPorId.forEach((id, datos) {
      batch.insert(
        'registros',
        {
          'coleccion': coleccion,
          'id': id,
          'datos': jsonEncode(datos),
          'pendiente': pendiente ? 1 : 0,
          'eliminado': 0,
          'actualizado': _ahora,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    });
    await batch.commit(noResult: true);
  }

  @override
  Future<void> eliminar(String coleccion, String id, {bool pendiente = false}) async {
    if (!pendiente) {
      await _db.delete(
        'registros',
        where: 'coleccion = ? AND id = ?',
        whereArgs: [coleccion, id],
      );
      return;
    }
    // Lápida: se conserva hasta que el servidor confirme el borrado.
    await _db.update(
      'registros',
      {'eliminado': 1, 'pendiente': 1, 'actualizado': _ahora},
      where: 'coleccion = ? AND id = ?',
      whereArgs: [coleccion, id],
    );
  }

  @override
  Future<void> reemplazarDesdeServidor(
    String coleccion,
    Map<String, Map<String, dynamic>> datosPorId,
  ) async {
    await _db.transaction((txn) async {
      await txn.delete(
        'registros',
        where: 'coleccion = ? AND pendiente = 0',
        whereArgs: [coleccion],
      );
      final pendientes = (await txn.query(
        'registros',
        columns: ['id'],
        where: 'coleccion = ? AND pendiente = 1',
        whereArgs: [coleccion],
      ))
          .map((f) => f['id'] as String)
          .toSet();
      final batch = txn.batch();
      datosPorId.forEach((id, datos) {
        if (pendientes.contains(id)) return;
        batch.insert('registros', {
          'coleccion': coleccion,
          'id': id,
          'datos': jsonEncode(datos),
          'pendiente': 0,
          'eliminado': 0,
          'actualizado': _ahora,
        });
      });
      await batch.commit(noResult: true);
    });
  }

  @override
  Future<List<CambioPendiente>> pendientes() async {
    final filas = await _db.query(
      'registros',
      where: 'pendiente = 1',
      orderBy: 'actualizado ASC',
    );
    return filas
        .map(
          (f) => CambioPendiente(
            coleccion: f['coleccion'] as String,
            id: f['id'] as String,
            datos: jsonDecode(f['datos'] as String) as Map<String, dynamic>,
            eliminado: f['eliminado'] == 1,
          ),
        )
        .toList();
  }

  @override
  Future<void> marcarSincronizado(String coleccion, String id) async {
    await _db.delete(
      'registros',
      where: 'coleccion = ? AND id = ? AND eliminado = 1',
      whereArgs: [coleccion, id],
    );
    await _db.update(
      'registros',
      {'pendiente': 0},
      where: 'coleccion = ? AND id = ?',
      whereArgs: [coleccion, id],
    );
  }

  @override
  Future<String?> meta(String clave) async {
    final filas = await _db.query('meta', where: 'clave = ?', whereArgs: [clave]);
    return filas.isEmpty ? null : filas.first['valor'] as String;
  }

  @override
  Future<void> guardarMeta(String clave, String valor) => _db.insert(
        'meta',
        {'clave': clave, 'valor': valor},
        conflictAlgorithm: ConflictAlgorithm.replace,
      );

  @override
  Future<void> borrarTodo() async {
    await _db.delete('registros');
    await _db.delete('meta');
  }
}

/// Implementación en memoria para pruebas unitarias y de widgets.
class MemoryLocalStore implements LocalStore {
  final _datos = <String, Map<String, _Registro>>{};
  final _meta = <String, String>{};

  Map<String, _Registro> _col(String c) => _datos.putIfAbsent(c, () => {});

  // Se copia el JSON para imitar la serialización real.
  Map<String, dynamic> _copia(Map<String, dynamic> m) =>
      jsonDecode(jsonEncode(m)) as Map<String, dynamic>;

  @override
  Future<List<Map<String, dynamic>>> todos(String coleccion) async => _col(coleccion)
      .values
      .where((r) => !r.eliminado)
      .map((r) => _copia(r.datos))
      .toList();

  @override
  Future<Map<String, dynamic>?> porId(String coleccion, String id) async {
    final r = _col(coleccion)[id];
    return (r == null || r.eliminado) ? null : _copia(r.datos);
  }

  @override
  Future<void> guardar(String coleccion, String id, Map<String, dynamic> datos,
          {bool pendiente = false}) =>
      guardarVarios(coleccion, {id: datos}, pendiente: pendiente);

  @override
  Future<void> guardarVarios(
    String coleccion,
    Map<String, Map<String, dynamic>> datosPorId, {
    bool pendiente = false,
  }) async {
    datosPorId.forEach((id, d) => _col(coleccion)[id] = _Registro(_copia(d), pendiente, false));
  }

  @override
  Future<void> eliminar(String coleccion, String id, {bool pendiente = false}) async {
    if (!pendiente) {
      _col(coleccion).remove(id);
    } else {
      final r = _col(coleccion)[id];
      if (r != null) _col(coleccion)[id] = _Registro(r.datos, true, true);
    }
  }

  @override
  Future<void> reemplazarDesdeServidor(
    String coleccion,
    Map<String, Map<String, dynamic>> datosPorId,
  ) async {
    final col = _col(coleccion);
    col.removeWhere((_, r) => !r.pendiente);
    datosPorId.forEach((id, d) {
      if (!col.containsKey(id)) col[id] = _Registro(_copia(d), false, false);
    });
  }

  @override
  Future<List<CambioPendiente>> pendientes() async => [
        for (final c in _datos.entries)
          for (final r in c.value.entries.where((e) => e.value.pendiente))
            CambioPendiente(
              coleccion: c.key,
              id: r.key,
              datos: r.value.datos,
              eliminado: r.value.eliminado,
            ),
      ];

  @override
  Future<void> marcarSincronizado(String coleccion, String id) async {
    final r = _col(coleccion)[id];
    if (r == null) return;
    if (r.eliminado) {
      _col(coleccion).remove(id);
    } else {
      _col(coleccion)[id] = _Registro(r.datos, false, false);
    }
  }

  @override
  Future<String?> meta(String clave) async => _meta[clave];

  @override
  Future<void> guardarMeta(String clave, String valor) async => _meta[clave] = valor;

  @override
  Future<void> borrarTodo() async {
    _datos.clear();
    _meta.clear();
  }
}

class _Registro {
  final Map<String, dynamic> datos;
  final bool pendiente;
  final bool eliminado;
  const _Registro(this.datos, this.pendiente, this.eliminado);
}
