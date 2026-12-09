import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:escomeet/app.dart';

import 'helpers.dart';

/// Prueba de humo de la UI: login → shell con 4 destinos (RF-01, RF-29).
void main() {
  testWidgets('inicia sesión y muestra la barra inferior', (tester) async {
    final overrides = await tester.runAsync(() => overridesDePrueba());
    await tester.pumpWidget(ProviderScope(
      overrides: overrides!,
      retry: (_, _) => null,
      child: const EscomeetApp(),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('ESCOMeet'), findsWidgets);
    expect(find.text('Entrar'), findsOneWidget);

    // Validación en tiempo real del identificador.
    await tester.enterText(find.byType(TextFormField).first, 'abc');
    await tester.tap(find.text('Entrar'));
    await tester.pump();
    expect(find.textContaining('Usa tu boleta'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField).first, '2023630001');
    await tester.enterText(find.byType(TextFormField).at(1), 'escomeet123');
    await tester.tap(find.text('Entrar'));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }

    final barra = find.byType(NavigationBar);
    expect(barra, findsOneWidget);
    for (final destino in ['Inicio', 'Citas', 'Horario', 'Perfil']) {
      expect(find.descendant(of: barra, matching: find.text(destino)), findsOneWidget);
    }
    expect(find.text('Hoy'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Accesos rápidos'), 300,
        scrollable: find.byType(Scrollable).first);
    expect(find.text('Accesos rápidos'), findsOneWidget);

    await tester.tap(find.descendant(of: barra, matching: find.text('Citas')));
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('Solicitar cita'), findsWidgets);
  });
}
