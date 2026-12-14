/// Configuración del backend leída en tiempo de compilación.
///
/// Las llaves NUNCA se escriben en el código (RNF-07). Se pasan con:
///
/// ```bash
/// flutter run --dart-define-from-file=env.json
/// ```
///
/// donde `env.json` está ignorado por Git (ver `env.example.json`).
/// Si no se definen, la app arranca en **modo demostración** (sin backend):
/// todos los datos viven en la base local SQLite del dispositivo.
class Env {
  const Env._();

  static const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  static const supabaseKey = String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');

  /// Esquema de deep link para OAuth (Google) y recuperación de contraseña.
  static const redirectUrl = 'mx.ipn.escom.escomeet://login-callback';

  static bool get backendConfigurado =>
      supabaseUrl.isNotEmpty && supabaseKey.isNotEmpty;
}
