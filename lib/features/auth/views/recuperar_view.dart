import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/env.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/validadores.dart';
import '../../../core/widgets/feedback.dart';
import '../viewmodels/sesion_viewmodel.dart';

/// Recuperación de contraseña por correo (RF-05).
class RecuperarView extends ConsumerStatefulWidget {
  const RecuperarView({super.key});

  @override
  ConsumerState<RecuperarView> createState() => _RecuperarViewState();
}

class _RecuperarViewState extends ConsumerState<RecuperarView> {
  final _formKey = GlobalKey<FormState>();
  final _correo = TextEditingController();
  bool _enviado = false;
  bool _cargando = false;

  @override
  void dispose() {
    _correo.dispose();
    super.dispose();
  }

  Future<void> _enviar() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _cargando = true);
    final ok = await Avisos.ejecutar(
      context,
      () => ref.read(sesionProvider.notifier).recuperarPassword(_correo.text.trim()),
    );
    if (mounted) {
      setState(() {
        _cargando = false;
        _enviado = ok;
      });
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Recuperar contraseña')),
        body: Form(
          key: _formKey,
          autovalidateMode: AutovalidateMode.onUserInteraction,
          child: ListView(padding: const EdgeInsets.all(24), children: [
            Icon(_enviado ? Icons.mark_email_read_outlined : Icons.lock_reset, size: 56, color: context.colors.primary),
            const SizedBox(height: 16),
            Text(
              _enviado
                  ? 'Si el correo está registrado, recibirás un enlace para crear una nueva contraseña.'
                      '${Env.backendConfigurado ? '' : '\n\n(Modo demostración: no se envían correos.)'}'
                  : 'Escribe el correo de tu cuenta y te enviaremos un enlace para restablecer tu contraseña.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            if (!_enviado) ...[
              TextFormField(
                controller: _correo,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(labelText: 'Correo', prefixIcon: Icon(Icons.email_outlined)),
                validator: Validadores.correo,
              ),
              const SizedBox(height: 16),
              FilledButton(onPressed: _cargando ? null : _enviar, child: const Text('Enviar enlace')),
            ] else
              FilledButton(onPressed: () => Navigator.pop(context), child: const Text('Volver')),
          ]),
        ),
      );
}
