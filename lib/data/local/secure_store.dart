import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show LocalStorage;

/// Almacenamiento cifrado de tokens y credenciales (RNF-07).
abstract class SecureStore {
  Future<String?> leer(String clave);
  Future<void> escribir(String clave, String valor);
  Future<void> borrar(String clave);
}

/// Usa Android Keystore mediante `flutter_secure_storage`.
class FlutterSecureStore implements SecureStore {
  final FlutterSecureStorage _storage;

  const FlutterSecureStore([this._storage = const FlutterSecureStorage()]);

  @override
  Future<String?> leer(String clave) => _storage.read(key: clave);

  @override
  Future<void> escribir(String clave, String valor) =>
      _storage.write(key: clave, value: valor);

  @override
  Future<void> borrar(String clave) => _storage.delete(key: clave);
}

/// Implementación en memoria para pruebas.
class MemorySecureStore implements SecureStore {
  final _valores = <String, String>{};

  @override
  Future<String?> leer(String clave) async => _valores[clave];

  @override
  Future<void> escribir(String clave, String valor) async => _valores[clave] = valor;

  @override
  Future<void> borrar(String clave) async => _valores.remove(clave);
}

/// Adaptador para que Supabase guarde su sesión (JWT + refresh token) en el
/// almacenamiento seguro en lugar de SharedPreferences.
class SupabaseSecureLocalStorage extends LocalStorage {
  static const _clave = 'escomeet_supabase_session';
  final SecureStore _store;

  const SupabaseSecureLocalStorage(this._store);

  @override
  Future<void> initialize() async {}

  @override
  Future<bool> hasAccessToken() async => (await _store.leer(_clave)) != null;

  @override
  Future<String?> accessToken() => _store.leer(_clave);

  @override
  Future<void> persistSession(String persistSessionString) =>
      _store.escribir(_clave, persistSessionString);

  @override
  Future<void> removePersistedSession() => _store.borrar(_clave);
}
