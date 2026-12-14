import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/vistas_estado.dart';
import '../../../data/providers.dart';
import '../../../domain/models/cita.dart';
import '../../../domain/rules/reglas_cita.dart';
import '../viewmodels/citas_viewmodel.dart';

/// QR dinámico de asistencia que muestra el profesor (RF-24). Se renueva
/// automáticamente antes de expirar para que no pueda reutilizarse.
class QrAsistenciaView extends ConsumerStatefulWidget {
  final String citaId;
  const QrAsistenciaView({super.key, required this.citaId});

  @override
  ConsumerState<QrAsistenciaView> createState() => _QrAsistenciaViewState();
}

class _QrAsistenciaViewState extends ConsumerState<QrAsistenciaView> {
  Timer? _renovar;
  Timer? _reloj;
  Cita? _cita;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _generar();
    _renovar = Timer.periodic(ReglasCita.vigenciaQr - const Duration(seconds: 10), (_) => _generar());
    _reloj = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    // RNF-11: liberar temporizadores.
    _renovar?.cancel();
    _reloj?.cancel();
    super.dispose();
  }

  Future<void> _generar() async {
    final actual = ref.read(citaPorIdProvider(widget.citaId));
    if (actual == null) return;
    try {
      final c = await ref.read(citasProvider.notifier).generarQr(actual);
      if (mounted) setState(() => _cita = c);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e);
      _renovar?.cancel();
      Avisos.error(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cita = ref.watch(citaPorIdProvider(widget.citaId)) ?? _cita;
    final cat = ref.watch(catalogoProvider).value;
    final qr = _cita;
    final restante = qr?.qrExpira?.difference(DateTime.now()).inSeconds ?? 0;
    return Scaffold(
      appBar: AppBar(title: const Text('Asistencia')),
      body: _error != null
          ? VistaError(error: _error!, reintentar: () {
              setState(() => _error = null);
              _generar();
            })
          : qr == null || cita == null
              ? const VistaCargando(mensaje: 'Generando código')
              : ListView(padding: const EdgeInsets.all(24), children: [
                  Text('Pide a los alumnos que escaneen este código',
                      style: context.textos.titleMedium, textAlign: TextAlign.center),
                  const SizedBox(height: 16),
                  // Siempre oscuro sobre claro para que cualquier escáner lo lea.
                  Center(
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: AppTheme.light.colorScheme.surface,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Semantics(
                        label: 'Código QR de asistencia',
                        child: QrImageView(
                          data: ReglasCita.contenidoQr(qr),
                          size: 260,
                          eyeStyle: QrEyeStyle(eyeShape: QrEyeShape.square, color: AppTheme.light.colorScheme.onSurface),
                          dataModuleStyle: QrDataModuleStyle(
                            dataModuleShape: QrDataModuleShape.square,
                            color: AppTheme.light.colorScheme.onSurface,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    restante > 0 ? 'Se renueva en $restante s' : 'Renovando…',
                    textAlign: TextAlign.center,
                    style: context.textos.bodySmall,
                  ),
                  const SizedBox(height: 24),
                  Text('Asistencia (${cita.asistentes.length} de ${cita.alumnoIds.length})',
                      style: context.textos.titleSmall),
                  for (final id in cita.alumnoIds)
                    ListTile(
                      leading: Icon(
                        cita.asistentes.contains(id) ? Icons.check_circle : Icons.radio_button_unchecked,
                        color: cita.asistentes.contains(id) ? context.palette.exito : context.colors.outline,
                      ),
                      title: Text(cat?.nombreDe(id) ?? id),
                      subtitle: Text(cita.asistentes.contains(id) ? 'Presente' : 'Sin registrar'),
                    ),
                ]),
    );
  }
}
