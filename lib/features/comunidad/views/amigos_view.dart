import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/comunes.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/vistas_estado.dart';
import '../../../data/providers.dart';
import '../../../domain/models/catalogo.dart';
import '../../../domain/models/social.dart';
import '../../../domain/models/usuario.dart';
import '../../auth/viewmodels/sesion_viewmodel.dart';
import '../viewmodels/comunidad_viewmodel.dart';
import 'horario_amigo_view.dart';

/// Red de compañeros del alumno (RF-26).
///
/// Permite compartir el código personal (texto o QR), enviar solicitudes por
/// código o escaneando un QR, responder solicitudes recibidas y administrar
/// la lista de amigos. El horario solo se comparte con amistades aceptadas
/// (RNF-08: privacidad).
class AmigosView extends ConsumerStatefulWidget {
  const AmigosView({super.key});

  @override
  ConsumerState<AmigosView> createState() => _AmigosViewState();
}

class _AmigosViewState extends ConsumerState<AmigosView> {
  final _codigoCtrl = TextEditingController();
  bool _enviando = false;

  @override
  void dispose() {
    _codigoCtrl.dispose();
    super.dispose();
  }

  Future<void> _enviar(String codigo) async {
    if (codigo.trim().isEmpty) {
      Avisos.info(context, 'Escribe el código de tu compañero o escanea su QR.');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() => _enviando = true);
    final ok = await Avisos.ejecutar(
      context,
      () => ref.read(comunidadViewModelProvider).invitar(codigo),
      exito: 'Solicitud enviada. Podrán ver sus horarios cuando la acepte.',
    );
    if (!mounted) return;
    setState(() => _enviando = false);
    if (ok) _codigoCtrl.clear();
  }

  Future<void> _escanear() async {
    final leido = await EscanerQrView.abrir(
      context,
      titulo: 'Escanear código de amigo',
      instrucciones:
          'Apunta la cámara al QR que tu compañero muestra en '
          'Amigos › Mostrar QR.',
    );
    if (leido == null || !mounted) return;
    await _enviar(leido);
  }

  @override
  Widget build(BuildContext context) {
    final yo = ref.watch(usuarioActualProvider);
    final valor = ref.watch(catalogoProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Amigos')),
      body: !yo.esAlumno
          ? const VistaVacia(
              icono: Icons.group_off_outlined,
              titulo: 'Función para alumnos',
              mensaje:
                  'La red de compañeros y el horario compartido están disponibles '
                  'solo para alumnos.',
            )
          : AsyncVista<Catalogo>(
              valor: valor,
              reintentar: () => ref.invalidate(catalogoProvider),
              datos: (cat) => _contenido(context, cat, yo),
            ),
    );
  }

  Widget _contenido(BuildContext context, Catalogo cat, Usuario yo) {
    final mias = cat.amistades.where((a) => a.involucra(yo.id)).toList();
    final recibidas = mias
        .where((a) => a.estado == EstadoAmistad.pendiente && a.paraId == yo.id)
        .toList();
    final enviadas = mias
        .where((a) => a.estado == EstadoAmistad.pendiente && a.deId == yo.id)
        .toList();
    final amigos = mias.where((a) => a.estado == EstadoAmistad.aceptada).toList()
      ..sort((a, b) => cat.nombreDe(a.otro(yo.id)).compareTo(cat.nombreDe(b.otro(yo.id))));

    return ListView(
      padding: const EdgeInsets.only(bottom: 32),
      children: [
        const _AvisoPrivacidad(),
        const TituloSeccion('Mi código'),
        _MiCodigo(yo: yo),
        const TituloSeccion('Agregar amigo'),
        _AgregarAmigo(
          controller: _codigoCtrl,
          enviando: _enviando,
          onEnviar: _enviar,
          onEscanear: _escanear,
        ),
        if (recibidas.isNotEmpty) ...[
          TituloSeccion('Solicitudes recibidas (${recibidas.length})'),
          for (final a in recibidas) _SolicitudRecibida(amistad: a, usuario: cat.usuario(a.deId)),
        ],
        if (enviadas.isNotEmpty) ...[
          TituloSeccion('Solicitudes enviadas (${enviadas.length})'),
          for (final a in enviadas) _SolicitudEnviada(amistad: a, usuario: cat.usuario(a.paraId)),
        ],
        TituloSeccion('Mis amigos (${amigos.length})'),
        if (amigos.isEmpty)
          const VistaVacia(
            icono: Icons.diversity_3_outlined,
            titulo: 'Aún no tienes amigos agregados',
            mensaje:
                'Comparte tu código o escanea el de un compañero para ver sus '
                'horarios y coordinarse mejor.',
          )
        else
          for (final a in amigos) _AmigoTile(amistad: a, usuario: cat.usuario(a.otro(yo.id))),
      ],
    );
  }
}

/// Mensaje fijo sobre con quién se comparte el horario (RNF-08).
class _AvisoPrivacidad extends StatelessWidget {
  const _AvisoPrivacidad();

  @override
  Widget build(BuildContext context) => Card(
    color: context.colors.secondaryContainer,
    margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.lock_outline, color: context.colors.onSecondaryContainer),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'Tu horario solo lo ven tus amigos aceptados. Las solicitudes '
              'pendientes o rechazadas no tienen acceso a él, y puedes eliminar '
              'una amistad en cualquier momento.',
              style: context.textos.bodyMedium?.copyWith(
                color: context.colors.onSecondaryContainer,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

/// Código personal con acciones de copiar y mostrar QR.
class _MiCodigo extends StatelessWidget {
  final Usuario yo;
  const _MiCodigo({required this.yo});

  @override
  Widget build(BuildContext context) {
    final codigo = Catalogo.codigoDe(yo.id);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Semantics(
              label: 'Tu código de amistad es ${codigo.split('').join(' ')}',
              excludeSemantics: true,
              child: SelectableText(
                codigo,
                style: context.textos.headlineMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                  letterSpacing: 4,
                  color: context.colors.primary,
                ),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Compártelo con tus compañeros para que te envíen una solicitud.',
              style: context.textos.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: () async {
                    await Clipboard.setData(ClipboardData(text: codigo));
                    if (context.mounted) Avisos.exito(context, 'Código copiado.');
                  },
                  icon: const Icon(Icons.copy),
                  label: const Text('Copiar'),
                ),
                FilledButton.tonalIcon(
                  onPressed: () => _mostrarQr(context, codigo),
                  icon: const Icon(Icons.qr_code_2),
                  label: const Text('Mostrar QR'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _mostrarQr(BuildContext context, String codigo) {
    showDialog<void>(
      context: context,
      builder: (ctx) {
        final colors = ctx.colors;
        final qrClaro = AppTheme.light.colorScheme;
        return AlertDialog(
          icon: const Icon(Icons.qr_code_2),
          title: const Text('Mi código QR'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // El QR siempre se pinta oscuro sobre claro: muchos escáneres
              // no leen códigos invertidos en modo oscuro.
              DecoratedBox(
                decoration: BoxDecoration(
                  color: qrClaro.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: colors.outlineVariant),
                ),
                // Tamaño fijo: AlertDialog calcula su ancho intrínseco y QrImageView
                // usa LayoutBuilder internamente.
                child: SizedBox(
                  width: 232,
                  height: 232,
                  child: QrImageView(
                    data: ComunidadViewModel.contenidoQr(yo.id),
                    size: 232,
                    padding: const EdgeInsets.all(16),
                    backgroundColor: qrClaro.surface,
                    errorCorrectionLevel: QrErrorCorrectLevel.M,
                    semanticsLabel: 'Código QR de amistad de ${yo.nombreMostrar}',
                    eyeStyle: QrEyeStyle(eyeShape: QrEyeShape.square, color: qrClaro.onSurface),
                    dataModuleStyle: QrDataModuleStyle(
                      dataModuleShape: QrDataModuleShape.square,
                      color: qrClaro.onSurface,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                codigo,
                style: ctx.textos.titleLarge?.copyWith(
                  letterSpacing: 4,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Pide a tu compañero que lo escanee desde Amigos › Escanear QR.',
                textAlign: TextAlign.center,
                style: ctx.textos.bodyMedium,
              ),
            ],
          ),
          actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cerrar'))],
        );
      },
    );
  }
}

/// Captura de código y escaneo de QR para enviar una solicitud.
class _AgregarAmigo extends StatelessWidget {
  final TextEditingController controller;
  final bool enviando;
  final ValueChanged<String> onEnviar;
  final VoidCallback onEscanear;

  const _AgregarAmigo({
    required this.controller,
    required this.enviando,
    required this.onEnviar,
    required this.onEscanear,
  });

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: controller,
            enabled: !enviando,
            textCapitalization: TextCapitalization.characters,
            textInputAction: TextInputAction.send,
            autocorrect: false,
            maxLength: 12,
            onSubmitted: onEnviar,
            decoration: const InputDecoration(
              labelText: 'Código de tu compañero',
              hintText: 'Ej. K0A1B2',
              prefixIcon: Icon(Icons.person_add_alt_1_outlined),
              counterText: '',
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.end,
            children: [
              OutlinedButton.icon(
                onPressed: enviando ? null : onEscanear,
                icon: const Icon(Icons.qr_code_scanner),
                label: const Text('Escanear QR'),
              ),
              FilledButton.icon(
                onPressed: enviando ? null : () => onEnviar(controller.text),
                icon: enviando
                    ? const SizedBox.square(
                        dimension: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.send),
                label: Text(enviando ? 'Enviando…' : 'Enviar solicitud'),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}

/// Avatar del usuario o un icono genérico si ya no existe en el catálogo.
class _Avatar extends StatelessWidget {
  final Usuario? usuario;
  const _Avatar(this.usuario);

  @override
  Widget build(BuildContext context) {
    final u = usuario;
    if (u != null) return AvatarUsuario(usuario: u);
    return CircleAvatar(
      radius: 22,
      backgroundColor: context.colors.surfaceContainerHighest,
      foregroundColor: context.colors.onSurfaceVariant,
      child: const Icon(Icons.person_outline),
    );
  }
}

String _detalleAlumno(Usuario? u) {
  if (u == null) return 'Alumno';
  final partes = [
    if (u.carrera != null) u.carrera!.codigo,
    if (u.semestre != null) '${u.semestre}° semestre',
  ];
  return partes.isEmpty ? 'Alumno' : partes.join(' · ');
}

/// Solicitud entrante con botones para aceptar o rechazar.
class _SolicitudRecibida extends ConsumerWidget {
  final Amistad amistad;
  final Usuario? usuario;

  const _SolicitudRecibida({required this.amistad, required this.usuario});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final nombre = usuario?.nombreMostrar ?? 'Un compañero';
    return Card(
      child: Padding(
        padding: const EdgeInsets.only(bottom: 8, right: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            ListTile(
              leading: _Avatar(usuario),
              title: Text(nombre),
              subtitle: Row(
                children: [
                  const Icon(Icons.mail_outline, size: 16),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text('Quiere compartir horarios contigo · ${_detalleAlumno(usuario)}'),
                  ),
                ],
              ),
            ),
            Wrap(
              spacing: 8,
              children: [
                TextButton.icon(
                  onPressed: () => Avisos.ejecutar(
                    context,
                    () => ref.read(comunidadViewModelProvider).responder(amistad, aceptar: false),
                    exito: 'Solicitud rechazada.',
                  ),
                  icon: const Icon(Icons.close),
                  label: const Text('Rechazar'),
                ),
                FilledButton.tonalIcon(
                  onPressed: () => Avisos.ejecutar(
                    context,
                    () => ref.read(comunidadViewModelProvider).responder(amistad, aceptar: true),
                    exito: 'Ahora $nombre y tú comparten horarios.',
                  ),
                  icon: const Icon(Icons.check),
                  label: const Text('Aceptar'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Solicitud enviada en espera; se puede cancelar.
class _SolicitudEnviada extends ConsumerWidget {
  final Amistad amistad;
  final Usuario? usuario;

  const _SolicitudEnviada({required this.amistad, required this.usuario});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final nombre = usuario?.nombreMostrar ?? 'Compañero';
    return Card(
      child: ListTile(
        leading: _Avatar(usuario),
        title: Text(nombre),
        subtitle: Row(
          children: [
            Icon(Icons.hourglass_top, size: 16, color: context.palette.pendiente),
            const SizedBox(width: 4),
            const Expanded(child: Text('Pendiente de respuesta')),
          ],
        ),
        trailing: IconButton(
          tooltip: 'Cancelar solicitud a $nombre',
          icon: const Icon(Icons.cancel_outlined),
          onPressed: () async {
            final ok = await Avisos.confirmar(
              context,
              titulo: 'Cancelar solicitud',
              mensaje: 'Se retirará la solicitud enviada a $nombre.',
              confirmar: 'Retirar',
            );
            if (!ok || !context.mounted) return;
            await Avisos.ejecutar(
              context,
              () => ref.read(comunidadViewModelProvider).eliminarAmistad(amistad),
              exito: 'Solicitud cancelada.',
            );
          },
        ),
      ),
    );
  }
}

enum _AccionAmigo { horario, eliminar }

/// Amigo aceptado: abre su horario o permite eliminar la amistad.
class _AmigoTile extends ConsumerWidget {
  final Amistad amistad;
  final Usuario? usuario;

  const _AmigoTile({required this.amistad, required this.usuario});

  void _verHorario(BuildContext context) => Navigator.push(
    context,
    MaterialPageRoute(builder: (_) => HorarioAmigoView(amigoId: usuario!.id)),
  );

  Future<void> _eliminar(BuildContext context, WidgetRef ref, String nombre) async {
    final ok = await Avisos.confirmar(
      context,
      titulo: 'Eliminar amistad',
      mensaje:
          '$nombre dejará de ver tu horario y tú el suyo. '
          'Podrán volver a agregarse con su código.',
      confirmar: 'Eliminar',
    );
    if (!ok || !context.mounted) return;
    await Avisos.ejecutar(
      context,
      () => ref.read(comunidadViewModelProvider).eliminarAmistad(amistad),
      exito: 'Amistad eliminada.',
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final nombre = usuario?.nombreMostrar ?? 'Usuario no disponible';
    return Card(
      child: ListTile(
        leading: _Avatar(usuario),
        title: Text(nombre),
        subtitle: Text(
          usuario == null
              ? 'Su perfil ya no está disponible'
              : '${_detalleAlumno(usuario)} · Ver horario',
        ),
        onTap: usuario == null ? null : () => _verHorario(context),
        trailing: PopupMenuButton<_AccionAmigo>(
          tooltip: 'Opciones de $nombre',
          onSelected: (accion) {
            switch (accion) {
              case _AccionAmigo.horario:
                _verHorario(context);
              case _AccionAmigo.eliminar:
                _eliminar(context, ref, nombre);
            }
          },
          itemBuilder: (_) => [
            if (usuario != null)
              const PopupMenuItem(
                value: _AccionAmigo.horario,
                child: ListTile(
                  leading: Icon(Icons.calendar_month_outlined),
                  title: Text('Ver horario'),
                ),
              ),
            PopupMenuItem(
              value: _AccionAmigo.eliminar,
              child: ListTile(
                leading: Icon(Icons.person_remove_outlined, color: context.colors.error),
                title: Text('Eliminar amistad', style: TextStyle(color: context.colors.error)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
