import 'dart:convert';
import 'dart:math';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/config/env.dart';
import '../../core/errors/app_exception.dart';
import '../../domain/models/usuario.dart';
import '../../domain/repositories/repositorios.dart';
import '../local/local_store.dart';
import '../local/secure_store.dart';
import 'repositorios_impl.dart';

/// Aviso (no error) cuando el registro requiere confirmar el correo.
class ConfirmacionPendiente extends AppException {
  const ConfirmacionPendiente(super.mensaje);
}

/// Autenticación del **modo demostración** (sin backend).
///
/// Simula al proveedor de autenticación dentro del dispositivo: el token de
/// sesión y las credenciales de cuentas nuevas se guardan cifrados con
/// `flutter_secure_storage`. Cuando hay backend se usa
/// [SupabaseAuthRepository] y este repositorio no interviene.
class LocalAuthRepository implements AuthRepository {
  static const claveToken = 'escomeet_token';
  static const passwordDemo = 'escomeet123';

  final LocalStore _local;
  final SecureStore _secure;
  final Random _random;

  LocalAuthRepository(this._local, this._secure, [Random? random])
      : _random = random ?? Random.secure();

  Future<List<Usuario>> _usuarios() async =>
      (await _local.todos(Tablas.perfiles)).map(Usuario.fromJson).toList();

  Usuario? _buscar(List<Usuario> usuarios, String identificador) {
    final id = identificador.trim().toLowerCase();
    for (final u in usuarios) {
      if (u.identificador.toLowerCase() == id ||
          u.correo?.toLowerCase() == id ||
          u.correoInstitucional?.toLowerCase() == id) {
        return u;
      }
    }
    return null;
  }

  @override
  Future<Usuario?> restaurarSesion() async {
    final raw = await _secure.leer(claveToken);
    if (raw == null) return null;
    try {
      final token = jsonDecode(raw) as Map<String, dynamic>;
      final datos = await _local.porId(Tablas.perfiles, token['sub'] as String);
      return datos == null ? null : Usuario.fromJson(datos);
    } catch (_) {
      await _secure.borrar(claveToken);
      return null;
    }
  }

  @override
  Future<Usuario> iniciarSesion(String identificador, String password) async {
    final usuario = _buscar(await _usuarios(), identificador);
    final guardada = usuario == null ? null : await _secure.leer('cred_${usuario.id}');
    final esperada = guardada ?? passwordDemo;
    if (usuario == null || password != esperada) {
      throw const AppException('Usuario o contraseña incorrectos.');
    }
    await _emitirToken(usuario.id);
    return usuario;
  }

  @override
  Future<Usuario> registrar(DatosRegistro d) async {
    final usuarios = await _usuarios();
    if (_buscar(usuarios, d.identificador) != null) {
      throw const AppException('Ya existe una cuenta con esa boleta o número de empleado.');
    }
    if (_buscar(usuarios, d.correo) != null) {
      throw const AppException('Ese correo ya está registrado.');
    }
    final esInstitucional = d.correo.toLowerCase().endsWith('ipn.mx');
    final usuario = Usuario(
      id: 'U${DateTime.now().microsecondsSinceEpoch}',
      nombre: d.nombre.trim(),
      identificador: d.identificador.trim().toUpperCase(),
      rol: d.rol,
      turno: d.turno,
      genero: d.genero,
      correo: esInstitucional ? null : d.correo.trim(),
      correoInstitucional: esInstitucional ? d.correo.trim() : null,
      carrera: d.carrera,
      semestre: d.semestre,
    );
    await _local.guardar(Tablas.perfiles, usuario.id, usuario.toJson());
    await _secure.escribir('cred_${usuario.id}', d.password);
    await _emitirToken(usuario.id);
    return usuario;
  }

  @override
  Future<void> recuperarPassword(String correo) async {
    // En modo demostración no se envían correos; la UI lo indica.
  }

  @override
  Future<void> cerrarSesion() => _secure.borrar(claveToken);

  @override
  bool get soportaOAuth => false;

  @override
  Future<void> iniciarConGoogle() async =>
      throw const AppException('Google requiere configurar el backend (Supabase).');

  Future<void> _emitirToken(String usuarioId) {
    final bytes = List<int>.generate(24, (_) => _random.nextInt(256));
    final token = {
      'sub': usuarioId,
      'token': base64UrlEncode(bytes),
      'iat': DateTime.now().toUtc().toIso8601String(),
    };
    return _secure.escribir(claveToken, jsonEncode(token));
  }
}

/// Autenticación con Supabase Auth (JWT). La contraseña la gestiona el
/// proveedor: nunca se guarda ni se procesa en el cliente (RNF-07).
class SupabaseAuthRepository implements AuthRepository {
  final SupabaseClient _client;
  final LocalStore _local;

  SupabaseAuthRepository(this._client, this._local);

  Future<Usuario?> _perfil(String id) async {
    try {
      final fila = await _client.from(Tablas.perfiles).select().eq('id', id).maybeSingle();
      if (fila != null) {
        await _local.guardar(Tablas.perfiles, id, fila);
        return Usuario.fromJson(fila);
      }
    } catch (_) {
      // Sin conexión: se usa la copia en caché.
    }
    final cache = await _local.porId(Tablas.perfiles, id);
    return cache == null ? null : Usuario.fromJson(cache);
  }

  @override
  Future<Usuario?> restaurarSesion() async {
    final user = _client.auth.currentUser;
    return user == null ? null : _perfil(user.id);
  }

  @override
  Future<Usuario> iniciarSesion(String identificador, String password) async {
    try {
      var correo = identificador.trim();
      if (!correo.contains('@')) {
        // Función SECURITY DEFINER que traduce boleta/núm. de empleado a correo.
        correo = await _client.rpc<String?>(
              'correo_por_identificador',
              params: {'p_identificador': correo.toUpperCase()},
            ) ??
            '';
        if (correo.isEmpty) throw const AppException('Usuario o contraseña incorrectos.');
      }
      final res = await _client.auth.signInWithPassword(email: correo, password: password);
      final perfil = await _perfil(res.user!.id);
      if (perfil == null) throw const AppException('Tu perfil aún no está disponible.');
      return perfil;
    } on AuthException catch (e) {
      throw AppException(
        e.code == 'invalid_credentials' ? 'Usuario o contraseña incorrectos.' : e.message,
      );
    }
  }

  @override
  Future<Usuario> registrar(DatosRegistro d) async {
    try {
      // Un trigger en la base crea la fila de `perfiles` con estos metadatos.
      final res = await _client.auth.signUp(
        email: d.correo.trim(),
        password: d.password,
        emailRedirectTo: Env.redirectUrl,
        data: {
          'nombre': d.nombre.trim(),
          'identificador': d.identificador.trim().toUpperCase(),
          'rol': d.rol.name,
          'turno': d.turno.name,
          'genero': d.genero.name,
          'carrera': d.carrera?.name,
          'semestre': d.semestre,
        },
      );
      if (res.session == null || res.user == null) {
        throw const ConfirmacionPendiente(
          'Te enviamos un correo para confirmar tu cuenta. Después inicia sesión.',
        );
      }
      final perfil = await _perfil(res.user!.id);
      if (perfil == null) throw const AppException('No se pudo crear tu perfil.');
      return perfil;
    } on AuthException catch (e) {
      throw AppException(e.message);
    }
  }

  @override
  Future<void> recuperarPassword(String correo) async {
    try {
      await _client.auth.resetPasswordForEmail(correo.trim(), redirectTo: Env.redirectUrl);
    } on AuthException catch (e) {
      throw AppException(e.message);
    }
  }

  @override
  Future<void> cerrarSesion() => _client.auth.signOut();

  @override
  bool get soportaOAuth => true;

  @override
  Future<void> iniciarConGoogle() async {
    await _client.auth.signInWithOAuth(OAuthProvider.google, redirectTo: Env.redirectUrl);
  }
}
