import 'package:flutter/material.dart';

/// Paleta de marca de ESCOMeet. Es el ÚNICO lugar donde se declaran colores:
/// las vistas los obtienen de `Theme.of(context)` o de [EscomeetPalette].
class _Marca {
  static const primario = Color(0xFF2F2FE4);
  static const azulProfundo = Color(0xFF162E93);
  static const marino = Color(0xFF1A1953);
  static const noche = Color(0xFF080616);
  static const error = Color(0xFFD32F2F);
}

/// Colores semánticos adicionales a [ColorScheme] (estados de cita, avisos y
/// tonos de materias), con variantes para modo claro y oscuro.
@immutable
class EscomeetPalette extends ThemeExtension<EscomeetPalette> {
  final Color exito;
  final Color advertencia;
  final Color info;
  final Color pendiente;
  final Color aceptada;
  final Color rechazada;
  final Color reagendada;
  final Color cancelada;
  final Color finalizada;
  final List<Color> materias;
  final Color sobreMateria;
  final Color encabezadoInicio;
  final Color encabezadoFin;

  /// Texto sobre el degradado del encabezado (contraste ≥ 4.5:1 en ambos modos).
  final Color sobreEncabezado;

  const EscomeetPalette({
    required this.exito,
    required this.advertencia,
    required this.info,
    required this.pendiente,
    required this.aceptada,
    required this.rechazada,
    required this.reagendada,
    required this.cancelada,
    required this.finalizada,
    required this.materias,
    required this.sobreMateria,
    required this.encabezadoInicio,
    required this.encabezadoFin,
    required this.sobreEncabezado,
  });

  static const claro = EscomeetPalette(
    exito: Color(0xFF1B7F3B),
    advertencia: Color(0xFF8A5A00),
    info: Color(0xFF00658A),
    pendiente: Color(0xFF8A5A00),
    aceptada: Color(0xFF1B7F3B),
    rechazada: Color(0xFFB3261E),
    reagendada: Color(0xFF5B3FC4),
    cancelada: Color(0xFF5F6368),
    finalizada: Color(0xFF00658A),
    materias: [
      Color(0xFFFFD6E0),
      Color(0xFFC0E8F9),
      Color(0xFFFFE4C4),
      Color(0xFFD6CCF0),
      Color(0xFFFFF3B0),
      Color(0xFFB8E0D2),
      Color(0xFFF5C6AA),
      Color(0xFFD4F0C0),
    ],
    sobreMateria: Color(0xFF1C1B1F),
    encabezadoInicio: _Marca.primario,
    encabezadoFin: _Marca.azulProfundo,
    sobreEncabezado: Color(0xFFFFFFFF),
  );

  static const oscuro = EscomeetPalette(
    exito: Color(0xFF7DDC93),
    advertencia: Color(0xFFFFC75F),
    info: Color(0xFF7FD3F7),
    pendiente: Color(0xFFFFC75F),
    aceptada: Color(0xFF7DDC93),
    rechazada: Color(0xFFFFB4AB),
    reagendada: Color(0xFFC9B8FF),
    cancelada: Color(0xFFBDC1C6),
    finalizada: Color(0xFF7FD3F7),
    materias: [
      Color(0xFF5C2B3A),
      Color(0xFF1F4A5C),
      Color(0xFF5C4122),
      Color(0xFF3B3160),
      Color(0xFF5A5120),
      Color(0xFF22493E),
      Color(0xFF5E3624),
      Color(0xFF34502A),
    ],
    sobreMateria: Color(0xFFF4EFF4),
    encabezadoInicio: _Marca.azulProfundo,
    encabezadoFin: _Marca.marino,
    sobreEncabezado: Color(0xFFFFFFFF),
  );

  /// Color estable para una materia (mismo nombre → mismo color).
  Color colorDeMateria(String nombre) {
    var hash = 0;
    for (final unidad in nombre.codeUnits) {
      hash = (hash * 31 + unidad) & 0x7fffffff;
    }
    return materias[(hash * 7) % materias.length];
  }

  @override
  EscomeetPalette copyWith() => this;

  @override
  EscomeetPalette lerp(ThemeExtension<EscomeetPalette>? other, double t) {
    if (other is! EscomeetPalette) return this;
    Color l(Color a, Color b) => Color.lerp(a, b, t)!;
    return EscomeetPalette(
      exito: l(exito, other.exito),
      advertencia: l(advertencia, other.advertencia),
      info: l(info, other.info),
      pendiente: l(pendiente, other.pendiente),
      aceptada: l(aceptada, other.aceptada),
      rechazada: l(rechazada, other.rechazada),
      reagendada: l(reagendada, other.reagendada),
      cancelada: l(cancelada, other.cancelada),
      finalizada: l(finalizada, other.finalizada),
      materias: t < .5 ? materias : other.materias,
      sobreMateria: l(sobreMateria, other.sobreMateria),
      encabezadoInicio: l(encabezadoInicio, other.encabezadoInicio),
      encabezadoFin: l(encabezadoFin, other.encabezadoFin),
      sobreEncabezado: l(sobreEncabezado, other.sobreEncabezado),
    );
  }
}

/// Acceso corto: `context.palette.aceptada`.
extension EscomeetThemeContext on BuildContext {
  EscomeetPalette get palette =>
      Theme.of(this).extension<EscomeetPalette>() ?? EscomeetPalette.claro;
  ColorScheme get colors => Theme.of(this).colorScheme;
  TextTheme get textos => Theme.of(this).textTheme;
}

/// ThemeData único de la app (Material 3, claro y oscuro).
class AppTheme {
  const AppTheme._();

  static ThemeData get light => _construir(
        ColorScheme.fromSeed(
          seedColor: _Marca.primario,
          primary: _Marca.primario,
          error: _Marca.error,
        ),
        EscomeetPalette.claro,
      );

  static ThemeData get dark => _construir(
        ColorScheme.fromSeed(
          seedColor: _Marca.primario,
          brightness: Brightness.dark,
          surface: _Marca.noche,
        ),
        EscomeetPalette.oscuro,
      );

  static ThemeData _construir(ColorScheme cs, EscomeetPalette palette) {
    final redondeado = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
    );
    return ThemeData(
      useMaterial3: true,
      colorScheme: cs,
      extensions: [palette],
      // RNF-05: objetivos táctiles de 48 dp.
      materialTapTargetSize: MaterialTapTargetSize.padded,
      visualDensity: VisualDensity.standard,
      appBarTheme: AppBarTheme(
        backgroundColor: cs.surface,
        foregroundColor: cs.onSurface,
        centerTitle: false,
        scrolledUnderElevation: 2,
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: cs.surfaceContainerLow,
        shape: redondeado,
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      ),
      inputDecorationTheme: InputDecorationTheme(
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        filled: true,
        fillColor: cs.surfaceContainerHighest.withValues(alpha: .35),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(64, 48),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(64, 48),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
      ),
      chipTheme: ChipThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
      navigationBarTheme: NavigationBarThemeData(
        indicatorColor: cs.secondaryContainer,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
      ),
      snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
      listTileTheme: const ListTileThemeData(minVerticalPadding: 10),
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          // Gesto de regreso predictivo de Android.
          TargetPlatform.android: PredictiveBackPageTransitionsBuilder(),
        },
      ),
    );
  }
}
