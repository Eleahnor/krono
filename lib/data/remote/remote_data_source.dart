import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/errors/app_exception.dart';

/// Traduce errores de PostgreSQL/PostgREST a mensajes para el usuario.
///
/// * 23505 (único): distingue la franja de cita ocupada (RNF-09) de otros
///   duplicados (correo, boleta, folio…).
/// * 42501 (permiso): los triggers de `schema.sql` ya envían un mensaje en
///   español; las violaciones de RLS llegan en inglés y se generalizan.
AppException traducirErrorPostgrest(String? codigo, String mensaje) {
  final m = mensaje.toLowerCase();
  if (codigo == '23505') {
    if (m.contains('citas') || m.contains('horario')) {
      return const ConflictoException('Ese horario acaba de ser reservado por alguien más.');
    }
    if (m.contains('correo')) return const AppException('Ese correo ya está registrado.');
    if (m.contains('identificador') || m.contains('boleta')) {
      return const AppException('Ya existe una cuenta con esa boleta o número de empleado.');
    }
    if (m.contains('folio')) return const AppException('Ya existe un TT con ese folio.');
    return const AppException('Ese registro ya existe.');
  }
  if (codigo == '42501') {
    final esRls = m.contains('row-level security') || m.contains('permission denied');
    return AppException(esRls ? 'No tienes permiso para realizar esta acción.' : mensaje);
  }
  return AppException('El servidor rechazó la operación: $mensaje');
}

/// Fuente de datos remota (backend en la nube).
abstract class RemoteDataSource {
  Future<List<Map<String, dynamic>>> obtener(String tabla);
  Future<void> upsert(String tabla, Map<String, dynamic> datos);
  Future<void> insertar(String tabla, Map<String, dynamic> datos);

  /// Actualiza solo si la columna `version` coincide (control de
  /// concurrencia optimista, RNF-09). Devuelve `false` si nadie coincidió.
  Future<bool> actualizarSiVersion(
    String tabla,
    Map<String, dynamic> datos,
    int versionEsperada,
  );
  Future<void> eliminar(String tabla, String id);

  /// Llama a una función de PostgreSQL que devuelve filas.
  Future<List<Map<String, dynamic>>> rpc(String funcion, Map<String, dynamic> params);

  /// Emite el nombre de la tabla cada vez que cambia en el servidor
  /// (Supabase Realtime).
  Stream<String> cambios(List<String> tablas);
}

/// Implementación con Supabase (PostgREST + Realtime), sesión F26.
///
/// La seguridad la aplica PostgreSQL con Row Level Security
/// (`supabase/schema.sql`): cada consulta solo devuelve filas permitidas.
class SupabaseRemoteDataSource implements RemoteDataSource {
  final SupabaseClient _client;

  SupabaseRemoteDataSource(this._client);

  Future<T> _proteger<T>(Future<T> Function() accion) async {
    try {
      return await accion().timeout(const Duration(seconds: 15));
    } on PostgrestException catch (e) {
      throw traducirErrorPostgrest(e.code, e.message);
    } on AuthException catch (e) {
      throw AppException(e.message);
    }
  }

  @override
  Future<List<Map<String, dynamic>>> obtener(String tabla) => _proteger(
        () async => List<Map<String, dynamic>>.from(await _client.from(tabla).select()),
      );

  @override
  Future<void> upsert(String tabla, Map<String, dynamic> datos) =>
      _proteger(() => _client.from(tabla).upsert(datos));

  @override
  Future<void> insertar(String tabla, Map<String, dynamic> datos) =>
      _proteger(() => _client.from(tabla).insert(datos));

  @override
  Future<bool> actualizarSiVersion(
    String tabla,
    Map<String, dynamic> datos,
    int versionEsperada,
  ) =>
      _proteger(() async {
        final filas = await _client
            .from(tabla)
            .update(datos)
            .eq('id', datos['id'] as Object)
            .eq('version', versionEsperada)
            .select('id');
        return filas.isNotEmpty;
      });

  /// Si RLS bloquea el borrado, PostgREST responde sin filas en lugar de un
  /// error; se pide la fila borrada para distinguirlo.
  @override
  Future<void> eliminar(String tabla, String id) => _proteger(() async {
        final filas = await _client.from(tabla).delete().eq('id', id).select('id');
        if (filas.isEmpty) {
          throw const AppException('No tienes permiso para eliminar este registro.');
        }
      });

  @override
  Future<List<Map<String, dynamic>>> rpc(String funcion, Map<String, dynamic> params) =>
      _proteger(() async {
        final res = await _client.rpc<List<dynamic>>(funcion, params: params);
        return res.map((f) => Map<String, dynamic>.from(f as Map)).toList();
      });

  @override
  Stream<String> cambios(List<String> tablas) {
    late final StreamController<String> controller;
    RealtimeChannel? canal;
    controller = StreamController<String>(
      onListen: () {
        var c = _client.channel('escomeet-cambios');
        for (final tabla in tablas) {
          c = c.onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: tabla,
            callback: (_) => controller.add(tabla),
          );
        }
        canal = c..subscribe();
      },
      // RNF-11: liberar la suscripción cuando ya no se escucha.
      onCancel: () async {
        final c = canal;
        if (c != null) await _client.removeChannel(c);
      },
    );
    return controller.stream;
  }
}
