import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/env.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/validadores.dart';
import '../../../core/widgets/feedback.dart';
import '../../../data/providers.dart';
import '../../../data/repositories/auth_repository_impl.dart';
import '../viewmodels/sesion_viewmodel.dart';
import 'confirmar_correo.dart';
import 'recuperar_view.dart';
import 'registro_view.dart';

/// Inicio de sesión con boleta, número de empleado o correo (RF-01, RF-02).
class LoginView extends ConsumerStatefulWidget {
  const LoginView({super.key});

  @override
  ConsumerState<LoginView> createState() => _LoginViewState();
}

class _LoginViewState extends ConsumerState<LoginView> {
  final _formKey = GlobalKey<FormState>();
  final _identificador = TextEditingController();
  final _password = TextEditingController();
  bool _oculta = true;
  bool _cargando = false;

  static const _demo = <(String, String)>[
    ('Alumna ISC (TT)', '2023630001'),
    ('Alumno ISC', '2023630002'),
    ('Alumna LCD', '2023630004'),
    ('Alumna de movilidad', 'DAE63A0042'),
    ('Profesor', '10001'),
    ('Profesora (tutora)', '10004'),
    ('Director externo', 'laura.campos@empresa.mx'),
    ('CATT', '20001'),
    ('Moderador', '20002'),
  ];

  @override
  void dispose() {
    _identificador.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _entrar() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _cargando = true);
    try {
      await ref.read(sesionProvider.notifier).iniciarSesion(_identificador.text.trim(), _password.text);
    } on CorreoSinConfirmar catch (e) {
      if (mounted) await mostrarConfirmarCorreo(context, ref, correo: e.correo, mensaje: e.mensaje);
    } catch (e) {
      if (mounted) Avisos.error(context, e);
    } finally {
      if (mounted) setState(() => _cargando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final oauth = ref.watch(authRepositoryProvider).soportaOAuth;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Form(
                key: _formKey,
                autovalidateMode: AutovalidateMode.onUserInteraction,
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Center(
                    child: Image.asset(
                      'assets/branding/escomeet_logo.png',
                      width: 104,
                      height: 104,
                      semanticLabel: 'Logotipo de ESCOMeet',
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text('ESCOMeet', textAlign: TextAlign.center,
                      style: context.textos.displaySmall?.copyWith(color: context.colors.primary, fontWeight: FontWeight.bold)),
                  Text('Asesorías, tutorías y Trabajo Terminal en ESCOM',
                      textAlign: TextAlign.center, style: context.textos.bodyMedium),
                  const SizedBox(height: 32),
                  TextFormField(
                    controller: _identificador,
                    keyboardType: TextInputType.emailAddress,
                    textInputAction: TextInputAction.next,
                    autofillHints: const [AutofillHints.username],
                    decoration: const InputDecoration(
                      labelText: 'Boleta, No. de empleado o correo',
                      prefixIcon: Icon(Icons.badge_outlined),
                    ),
                    validator: Validadores.identificador,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _password,
                    obscureText: _oculta,
                    textInputAction: TextInputAction.done,
                    autofillHints: const [AutofillHints.password],
                    onFieldSubmitted: (_) => _entrar(),
                    decoration: InputDecoration(
                      labelText: 'Contraseña',
                      prefixIcon: const Icon(Icons.lock_outline),
                      suffixIcon: IconButton(
                        tooltip: _oculta ? 'Mostrar contraseña' : 'Ocultar contraseña',
                        icon: Icon(_oculta ? Icons.visibility : Icons.visibility_off),
                        onPressed: () => setState(() => _oculta = !_oculta),
                      ),
                    ),
                    validator: (v) => (v ?? '').isEmpty ? 'Ingresa tu contraseña' : null,
                  ),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const RecuperarView())),
                      child: const Text('¿Olvidaste tu contraseña?'),
                    ),
                  ),
                  const SizedBox(height: 8),
                  FilledButton(
                    onPressed: _cargando ? null : _entrar,
                    child: _cargando
                        ? const SizedBox.square(dimension: 22, child: CircularProgressIndicator(strokeWidth: 2))
                        : const Text('Entrar'),
                  ),
                  if (oauth) ...[
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      icon: const Icon(Icons.account_circle_outlined),
                      label: const Text('Continuar con Google'),
                      onPressed: () => Avisos.ejecutar(context, () => ref.read(sesionProvider.notifier).iniciarConGoogle()),
                    ),
                  ],
                  const SizedBox(height: 12),
                  TextButton(
                    onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const RegistroView())),
                    child: const Text('¿No tienes cuenta? Regístrate'),
                  ),
                  if (!Env.backendConfigurado) ...[
                    const SizedBox(height: 16),
                    Card(
                      margin: EdgeInsets.zero,
                      child: ExpansionTile(
                        leading: const Icon(Icons.science_outlined),
                        title: const Text('Cuentas de demostración'),
                        subtitle: const Text('Contraseña: escomeet123'),
                        children: [
                          for (final (etiqueta, id) in _demo)
                            ListTile(
                              dense: true,
                              title: Text(etiqueta),
                              subtitle: Text(id),
                              onTap: () => setState(() {
                                _identificador.text = id;
                                _password.text = 'escomeet123';
                              }),
                            ),
                        ],
                      ),
                    ),
                  ],
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
