import 'dart:convert';
import 'dart:math';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/config/env.dart';
import '../../core/errors/app_exception.dart';
import '../../core/utils/validadores.dart';
import '../../domain/models/usuario.dart';
import '../../domain/repositories/repositorios.dart';
import '../local/local_store.dart';
import '../local/secure_store.dart';
import 'repositorios_impl.dart';

/// Aviso (no error) cuando el registro requiere confirmar el correo.
class ConfirmacionPendiente extends AppException {
  final String correo;
  const ConfirmacionPendiente(super.mensaje, {this.correo = ''});
}

/// La cuenta existe pero su correo aún no está confirmado: no puede entrar.
class CorreoSinConfirmar extends AppException {
  final String correo;
  const CorreoSinConfirmar(this.correo)
    : super(
        'Confirma tu correo para entrar. Abre el enlace que te enviamos '
        '(revisa también la carpeta de spam).',
      );
}

/// Reglas de alta comunes a ambos modos (el servidor las vuelve a aplicar).
void _validarAlta(DatosRegistro d) {
  if (d.rol != Rol.alumno && d.rol != Rol.profesor) {
    throw const AppException('Solo puedes registrarte como alumno o profesor.');
  }
  final error = Validadores.correoRegistro(
    d.correo,
    esProfesor: d.rol == Rol.profesor,
  );
  if (error != null) throw AppException(error);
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
    final guardada = usuario == null
        ? null
        : await _secure.leer('cred_${usuario.id}');
    final esperada = guardada ?? passwordDemo;
    if (usuario == null || password != esperada) {
      throw const AppException('Usuario o contraseña incorrectos.');
    }
    await _emitirToken(usuario.id);
    return usuario;
  }

  /// En modo demostración no hay servidor de correo: la cuenta queda activa
  /// al instante (solo vive en este dispositivo).
  @override
  Future<Usuario> registrar(DatosRegistro d) async {
    _validarAlta(d);
    final usuarios = await _usuarios();
    if (_buscar(usuarios, d.identificador) != null) {
      throw const AppException(
        'Ya existe una cuenta con esa boleta o número de empleado.',
      );
    }
    if (_buscar(usuarios, d.correo) != null) {
      throw const AppException('Ese correo ya está registrado.');
    }
    final esInstitucional = Validadores.esCorreoInstitucional(d.correo);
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
      planId: d.planId,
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
  Future<void> reenviarConfirmacion(String correo) async {}

  @override
  Future<void> cerrarSesion() => _secure.borrar(claveToken);

  @override
  bool get soportaOAuth => false;

  @override
  Future<void> iniciarConGoogle() async => throw const AppException(
    'Google requiere configurar el backend (Supabase).',
  );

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
      final fila = await _client
          .from(Tablas.perfiles)
          .select()
          .eq('id', id)
          .maybeSingle();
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
        correo =
            await _client.rpc<String?>(
              'correo_por_identificador',
              params: {'p_identificador': correo.toUpperCase()},
            ) ??
            '';
        // Las cuentas sin confirmar todavía no tienen perfil (ver migración 2).
        if (correo.isEmpty) {
          throw const AppException(
            'Usuario o contraseña incorrectos. Si acabas de registrarte, confirma tu '
            'correo y entra con él la primera vez.',
          );
        }
      }
      final res = await _client.auth.signInWithPassword(
        email: correo,
        password: password,
      );
      final perfil = await _perfil(res.user!.id);
      if (perfil == null)
        throw const AppException('Tu perfil aún no está disponible.');
      return perfil;
    } on AuthException catch (e) {
      throw switch (e.code) {
        'email_not_confirmed' => CorreoSinConfirmar(
          identificador.contains('@') ? identificador.trim() : '',
        ),
        'invalid_credentials' => const AppException(
          'Usuario o contraseña incorrectos.',
        ),
        _ => AppException(e.message),
      };
    }
  }

  @override
  Future<Usuario> registrar(DatosRegistro d) async {
    _validarAlta(d);
    try {
      // Un trigger en la base crea la fila de `perfiles` con estos metadatos
      // cuando el correo queda confirmado.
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
          'plan_id': d.planId,
          'semestre': d.semestre,
        },
      );
      if (res.session == null || res.user == null) {
        throw ConfirmacionPendiente(
          'Te enviamos un enlace a ${d.correo.trim()} para confirmar tu cuenta. '
          'Ábrelo y después inicia sesión.',
          correo: d.correo.trim(),
        );
      }
      final perfil = await _perfil(res.user!.id);
      if (perfil == null)
        throw const AppException('No se pudo crear tu perfil.');
      return perfil;
    } on AuthException catch (e) {
      // GoTrue oculta el mensaje de los triggers ("Database error saving new
      // user"): boleta repetida o profesor sin correo @ipn.mx.
      if ((e.statusCode ?? '').startsWith('5') ||
          e.message.contains('Database error')) {
        throw const AppException(
          'No se pudo crear la cuenta. Revisa que tu boleta o número de empleado no '
          'esté registrado y, si eres profesor, que uses tu correo @ipn.mx.',
        );
      }
      throw AppException(e.message);
    }
  }

  @override
  Future<void> reenviarConfirmacion(String correo) async {
    try {
      await _client.auth.resend(
        type: OtpType.signup,
        email: correo.trim(),
        emailRedirectTo: Env.redirectUrl,
      );
    } on AuthException catch (e) {
      throw AppException(e.message);
    }
  }

  @override
  Future<void> recuperarPassword(String correo) async {
    try {
      await _client.auth.resetPasswordForEmail(
        correo.trim(),
        redirectTo: Env.redirectUrl,
      );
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
    await _client.auth.signInWithOAuth(
      OAuthProvider.google,
      redirectTo: Env.redirectUrl,
    );
  }
}
