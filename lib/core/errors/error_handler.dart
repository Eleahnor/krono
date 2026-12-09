import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// Manejo global de excepciones (RNF-10): ningún fallo de red o de servidor
/// debe cerrar la aplicación.
class ErrorHandler {
  const ErrorHandler._();

  static void registrar() {
    // Errores del framework (build, layout, paint).
    FlutterError.onError = (details) {
      FlutterError.presentError(details);
      _log(details.exception, details.stack);
    };

    // Errores asíncronos no capturados (Futures, Streams, plugins).
    PlatformDispatcher.instance.onError = (error, stack) {
      _log(error, stack);
      return true; // marcado como manejado: la app sigue viva.
    };

    // En release, un widget que falla muestra un aviso amable en lugar de la
    // pantalla roja.
    if (kReleaseMode) {
      ErrorWidget.builder = (details) => const Material(
            child: Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'No pudimos mostrar esta sección. Vuelve a intentarlo.',
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          );
    }
  }

  static void _log(Object error, StackTrace? stack) {
    debugPrint('[ESCOMeet] Error no controlado: $error\n$stack');
  }
}
