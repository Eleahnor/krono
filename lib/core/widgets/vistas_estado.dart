import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../errors/app_exception.dart';
import '../theme/app_theme.dart';

/// Estados de carga, vacío y error amables (RNF-04).

class VistaCargando extends StatelessWidget {
  final String? mensaje;
  const VistaCargando({super.key, this.mensaje});

  @override
  Widget build(BuildContext context) => Center(
        child: Semantics(
          label: mensaje ?? 'Cargando',
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const CircularProgressIndicator(),
            if (mensaje != null) ...[
              const SizedBox(height: 12),
              Text(mensaje!, style: context.textos.bodyMedium),
            ],
          ]),
        ),
      );
}

class VistaVacia extends StatelessWidget {
  final IconData icono;
  final String titulo;
  final String? mensaje;
  final Widget? accion;

  const VistaVacia({
    super.key,
    required this.icono,
    required this.titulo,
    this.mensaje,
    this.accion,
  });

  @override
  Widget build(BuildContext context) => Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(32),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(icono, size: 56, color: context.colors.outline),
            const SizedBox(height: 16),
            Text(titulo, style: context.textos.titleMedium, textAlign: TextAlign.center),
            if (mensaje != null) ...[
              const SizedBox(height: 8),
              Text(
                mensaje!,
                style: context.textos.bodyMedium?.copyWith(color: context.colors.onSurfaceVariant),
                textAlign: TextAlign.center,
              ),
            ],
            if (accion != null) ...[const SizedBox(height: 20), accion!],
          ]),
        ),
      );
}

class VistaError extends StatelessWidget {
  final Object error;
  final VoidCallback? reintentar;

  const VistaError({super.key, required this.error, this.reintentar});

  @override
  Widget build(BuildContext context) => VistaVacia(
        icono: Icons.cloud_off_outlined,
        titulo: 'Algo salió mal',
        mensaje: mensajeDeError(error),
        accion: reintentar == null
            ? null
            : OutlinedButton.icon(
                onPressed: reintentar,
                icon: const Icon(Icons.refresh),
                label: const Text('Reintentar'),
              ),
      );
}

/// Atajo para pintar un [AsyncValue] con los tres estados.
class AsyncVista<T> extends StatelessWidget {
  final AsyncValue<T> valor;
  final Widget Function(T datos) datos;
  final VoidCallback? reintentar;

  const AsyncVista({super.key, required this.valor, required this.datos, this.reintentar});

  @override
  Widget build(BuildContext context) => switch (valor) {
        AsyncValue(:final value?) => datos(value),
        AsyncValue(:final error?) => VistaError(error: error, reintentar: reintentar),
        _ => const VistaCargando(),
      };
}

/// Título de sección con tipografía por rol (Material 3).
class TituloSeccion extends StatelessWidget {
  final String texto;
  final Widget? accion;
  const TituloSeccion(this.texto, {super.key, this.accion});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 20, 8, 8),
        child: Row(children: [
          Expanded(
            child: Semantics(
              header: true,
              child: Text(texto, style: context.textos.titleMedium),
            ),
          ),
          ?accion,
        ]),
      );
}
