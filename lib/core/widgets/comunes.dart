import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../domain/models/usuario.dart';
import '../../features/notificaciones/viewmodels/notificaciones_viewmodel.dart';
import '../../features/notificaciones/views/notificaciones_view.dart';
import '../theme/app_theme.dart';

/// Foto de perfil o iniciales.
class AvatarUsuario extends StatelessWidget {
  final Usuario usuario;
  final double radio;

  const AvatarUsuario({super.key, required this.usuario, this.radio = 22});

  @override
  Widget build(BuildContext context) {
    final foto = usuario.fotoPath;
    final existe = foto != null && File(foto).existsSync();
    return Semantics(
      label: 'Foto de ${usuario.nombreMostrar}',
      image: true,
      child: CircleAvatar(
        radius: radio,
        backgroundColor: context.colors.primaryContainer,
        foregroundColor: context.colors.onPrimaryContainer,
        backgroundImage: existe ? FileImage(File(foto)) : null,
        child: existe
            ? null
            : Text(usuario.iniciales, style: TextStyle(fontSize: radio * .7, fontWeight: FontWeight.w600)),
      ),
    );
  }
}

/// Estado del profesor con icono, color y texto (no solo color, RNF-06).
class EstadoProfesorChip extends StatelessWidget {
  final EstadoProfesor estado;
  const EstadoProfesorChip(this.estado, {super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final (icono, color) = switch (estado) {
      EstadoProfesor.disponible => (Icons.check_circle, p.exito),
      EstadoProfesor.ocupado => (Icons.do_not_disturb_on, p.advertencia),
      EstadoProfesor.enClase => (Icons.school, p.info),
      EstadoProfesor.fuera => (Icons.logout, p.cancelada),
    };
    return Chip(
      visualDensity: VisualDensity.compact,
      avatar: Icon(icono, size: 18, color: color),
      label: Text(estado.etiqueta),
      side: BorderSide(color: color.withValues(alpha: .5)),
    );
  }
}

/// Campana con contador de no leídas.
class CampanaNotificaciones extends ConsumerWidget {
  const CampanaNotificaciones({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final n = ref.watch(noLeidasProvider);
    return IconButton(
      tooltip: n == 0 ? 'Notificaciones' : 'Notificaciones, $n sin leer',
      onPressed: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const NotificacionesView()),
      ),
      icon: Badge(
        isLabelVisible: n > 0,
        label: Text('$n'),
        child: const Icon(Icons.notifications_outlined),
      ),
    );
  }
}

/// Tarjeta de acceso rápido de la pantalla de Inicio (RNF-03).
class AccesoRapido extends StatelessWidget {
  final IconData icono;
  final String etiqueta;
  final VoidCallback onTap;

  const AccesoRapido({super.key, required this.icono, required this.etiqueta, required this.onTap});

  @override
  Widget build(BuildContext context) => Card(
        margin: EdgeInsets.zero,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(icono, color: context.colors.primary, size: 28),
              const SizedBox(height: 8),
              Text(etiqueta, textAlign: TextAlign.center, style: context.textos.labelLarge, maxLines: 2),
            ]),
          ),
        ),
      );
}

/// Escáner de códigos QR a pantalla completa. Devuelve el texto leído.
class EscanerQrView extends StatefulWidget {
  final String titulo;
  final String instrucciones;

  const EscanerQrView({super.key, required this.titulo, required this.instrucciones});

  static Future<String?> abrir(BuildContext context, {required String titulo, required String instrucciones}) =>
      Navigator.push<String>(
        context,
        MaterialPageRoute(builder: (_) => EscanerQrView(titulo: titulo, instrucciones: instrucciones)),
      );

  @override
  State<EscanerQrView> createState() => _EscanerQrViewState();
}

class _EscanerQrViewState extends State<EscanerQrView> {
  final _controller = MobileScannerController(formats: const [BarcodeFormat.qrCode]);
  bool _leido = false;

  @override
  void dispose() {
    _controller.dispose(); // RNF-11: liberar la cámara.
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(widget.titulo)),
        body: Stack(children: [
          MobileScanner(
            controller: _controller,
            onDetect: (captura) {
              final valor = captura.barcodes.firstOrNull?.rawValue;
              if (_leido || valor == null) return;
              _leido = true;
              Navigator.pop(context, valor);
            },
            errorBuilder: (context, error) => Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  'No se pudo abrir la cámara. Revisa el permiso en Ajustes.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: context.colors.onSurface),
                ),
              ),
            ),
          ),
          Align(
            alignment: Alignment.bottomCenter,
            child: SafeArea(
              child: Card(
                margin: const EdgeInsets.all(16),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(widget.instrucciones, textAlign: TextAlign.center),
                ),
              ),
            ),
          ),
        ]),
      );
}
