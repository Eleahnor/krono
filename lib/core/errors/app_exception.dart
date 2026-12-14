import 'dart:async';
import 'dart:io';

/// Error de negocio o de infraestructura con un mensaje pensado para el usuario.
///
/// Las reglas de dominio lanzan [AppException]; la capa de presentación
/// solo muestra [mensaje] (RNF-04: mensajes de error orientados al usuario).
class AppException implements Exception {
  final String mensaje;
  const AppException(this.mensaje);

  @override
  String toString() => mensaje;
}

/// Se lanza cuando otra persona modificó el mismo registro primero
/// (por ejemplo, dos alumnos reservando la misma franja). RNF-09.
class ConflictoException extends AppException {
  const ConflictoException(super.mensaje);
}

/// Traduce cualquier error a un texto entendible por el usuario.
String mensajeDeError(Object error) {
  if (error is AppException) return error.mensaje;
  if (error is SocketException || error is TimeoutException) {
    return 'Sin conexión. Revisa tu internet e intenta de nuevo.';
  }
  if (error is FormatException) {
    return 'Los datos recibidos tienen un formato inválido.';
  }
  return 'Ocurrió un error inesperado. Intenta de nuevo.';
}
