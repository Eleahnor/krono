import 'package:escomeet/core/theme/app_theme.dart';
import 'package:escomeet/features/croquis/plano_escom.dart';
import 'package:escomeet/features/croquis/views/croquis_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

/// Croquis vectorial (RF-11): ubicar un salón por su código.
void main() {
  test('cada edificio seleccionable tiene zona dentro del plano', () {
    for (final id in ['E1', 'E2', 'E3', 'E4', 'E5', 'LAB', 'GOB', 'AUD', 'CAF']) {
      final z = PlanoEscom.zonaDeEdificio(id);
      expect(z, isNotNull, reason: id);
      expect(const Rect.fromLTWH(0, 0, 1, 1).contains(z!.rect.center), isTrue, reason: id);
      expect(PlanoEscom.zonaEn(z.rect.center)?.edificioId, id);
    }
  });

  testWidgets('3114 resalta el Edificio 3, 1er piso, salón 14', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    final overrides = await tester.runAsync(() => overridesDePrueba());
    final semantica = tester.ensureSemantics();
    await tester.pumpWidget(ProviderScope(
      overrides: overrides!,
      retry: (_, _) => null,
      child: MaterialApp(theme: AppTheme.light, home: const CroquisView(ubicacion: '3114')),
    ));
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }

    expect(find.byType(CustomPaint), findsWidgets);
    expect(find.text('Edificio 3'), findsWidgets); // chip seleccionado y tarjeta
    expect(find.textContaining('1er piso'), findsWidgets);
    expect(find.bySemanticsLabel(RegExp(r'Salón 14 resaltado')), findsOneWidget);
    semantica.dispose();
  });
}
