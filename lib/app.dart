import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/theme/app_theme.dart';
import 'core/widgets/vistas_estado.dart';
import 'features/auth/viewmodels/sesion_viewmodel.dart';
import 'features/auth/views/login_view.dart';
import 'features/shell/home_shell.dart';

/// Raíz de la app: tema único, localización y selección de vista por sesión.
class EscomeetApp extends ConsumerWidget {
  const EscomeetApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sesion = ref.watch(sesionProvider);
    return MaterialApp(
      title: 'ESCOMeet',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: ref.watch(temaProvider),
      locale: const Locale('es', 'MX'),
      supportedLocales: const [Locale('es', 'MX'), Locale('es')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: switch (sesion) {
        AsyncValue(:final value?) => HomeShell(key: ValueKey(value.id)),
        AsyncValue(hasValue: true) || AsyncValue(hasError: true) => const LoginView(),
        _ => const Scaffold(body: VistaCargando(mensaje: 'Abriendo ESCOMeet')),
      },
    );
  }
}
