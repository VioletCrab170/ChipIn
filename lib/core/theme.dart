import 'package:flutter/cupertino.dart' show CupertinoPageTransitionsBuilder;
import 'package:flutter/material.dart';

/// Brand + Material 3 Expressive tokens.
///
/// Expressive = vibrant color scheme, heavier type, extra-large rounded
/// shapes, shape contrast (pill vs. scallop "cookie"), and springy motion.
class Brand {
  static const Color seed = Color(0xFF0E9F6E); // felt green
  static const Color coral = Color(0xFFFF5A4E); // hot chip red
  static const Color gold = Color(0xFFFFC53D); // winner gold
  static const Color ink = Color(0xFF0B1F17);

  /// Player avatar colors, picked to stay distinct in light and dark.
  static const List<Color> players = [
    Color(0xFFFF5A4E), // coral
    Color(0xFF7C5CFF), // violet
    Color(0xFF00B3A4), // teal
    Color(0xFFFFB020), // amber
    Color(0xFF2F80ED), // blue
    Color(0xFFE84393), // pink
    Color(0xFF27AE60), // green
    Color(0xFF8E6E53), // cocoa
  ];

  static Color player(int i) => players[i % players.length];
}

/// M3 Expressive motion tokens (cubic approximations of the spring specs).
class Motion {
  static const Curve spatialFast = Cubic(0.42, 1.67, 0.21, 0.90);
  static const Curve spatial = Cubic(0.38, 1.21, 0.22, 1.00);
  static const Curve spatialSlow = Cubic(0.39, 1.29, 0.35, 0.98);
  static const Curve effects = Cubic(0.31, 0.94, 0.34, 1.00);

  static const Duration fast = Duration(milliseconds: 350);
  static const Duration medium = Duration(milliseconds: 500);
  static const Duration slow = Duration(milliseconds: 650);
}

ThemeData buildTheme(Brightness brightness) {
  final scheme = ColorScheme.fromSeed(
    seedColor: Brand.seed,
    brightness: brightness,
    dynamicSchemeVariant: DynamicSchemeVariant.vibrant,
  );

  final base = ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    brightness: brightness,
  );

  final t = base.textTheme;
  final text = t.copyWith(
    displayLarge: t.displayLarge?.copyWith(
        fontWeight: FontWeight.w800, letterSpacing: -2, height: 1.0),
    displayMedium: t.displayMedium?.copyWith(
        fontWeight: FontWeight.w800, letterSpacing: -1.5, height: 1.0),
    displaySmall: t.displaySmall?.copyWith(
        fontWeight: FontWeight.w800, letterSpacing: -1, height: 1.05),
    headlineLarge:
        t.headlineLarge?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -1),
    headlineMedium: t.headlineMedium
        ?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -0.5),
    headlineSmall: t.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
    titleLarge: t.titleLarge?.copyWith(fontWeight: FontWeight.w700),
    titleMedium: t.titleMedium?.copyWith(fontWeight: FontWeight.w700),
    labelLarge: t.labelLarge?.copyWith(fontWeight: FontWeight.w700),
  );

  const pill = StadiumBorder();

  return base.copyWith(
    textTheme: text,
    scaffoldBackgroundColor: scheme.surface,
    appBarTheme: AppBarTheme(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      centerTitle: false,
      titleTextStyle: text.titleLarge?.copyWith(color: scheme.onSurface),
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      margin: EdgeInsets.zero,
      color: scheme.surfaceContainer,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        shape: pill,
        minimumSize: const Size(64, 56),
        padding: const EdgeInsets.symmetric(horizontal: 28),
        textStyle: text.titleMedium,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        shape: pill,
        minimumSize: const Size(64, 56),
        padding: const EdgeInsets.symmetric(horizontal: 24),
        textStyle: text.titleMedium,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(shape: pill, textStyle: text.labelLarge),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: SegmentedButton.styleFrom(
        minimumSize: const Size(0, 52),
        textStyle: text.labelLarge,
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: scheme.surfaceContainerHighest,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(20),
        borderSide: BorderSide.none,
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: scheme.surfaceContainerLow,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(36)),
      ),
    ),
    dialogTheme: DialogThemeData(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(32)),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
    ),
    chipTheme: base.chipTheme.copyWith(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
    pageTransitionsTheme: const PageTransitionsTheme(builders: {
      TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
      TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
    }),
  );
}
