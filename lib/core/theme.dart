import 'package:material_ui/material_ui.dart';

/// Sequoia Clarity palette: light glass surfaces, Apple-blue accents, and
/// zinc-slate text. Legacy token names are kept so existing screens inherit
/// the new look without a per-widget rewrite.
abstract final class StarsPalette {
  static const Color voidBlack = Color(0xFFF7F9FE);
  static const Color base = Color(0xFFF1F4FA);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color surfaceRaised = Color(0xFFFFFFFF);
  static const Color surfaceSunken = Color(0xFFF4F5FA);
  static const Color border = Color(0xFFE3E6EF);
  static const Color borderStrong = Color(0xFFCBD2E1);

  static const Color ink = Color(0xFF1A1B1F);
  static const Color inkMuted = Color(0xFF515154);
  static const Color inkFaint = Color(0xFF86868B);

  static const Color silver = Color(0xFF0071E3);
  static const Color chromeLight = Color(0xFFFFFFFF);
  static const Color chromeMid = Color(0xFF5E5CE6);
  static const Color chromeDark = Color(0xFF86868B);

  static const Color primary = Color(0xFF0071E3);
  static const Color primaryDeep = Color(0xFF0059B5);
  static const Color secondary = Color(0xFF5E5CE6);
  static const Color tertiary = Color(0xFF34C759);

  static const Color present = Color(0xFF1F9D48);
  static const Color late = Color(0xFFC77700);
  static const Color permit = Color(0xFF5E5CE6);
  static const Color absent = Color(0xFFD92D20);

  static const Color glass = Color(0xE6FFFFFF);
  static const Color glassSoft = Color(0xB3FFFFFF);

  static const LinearGradient chrome = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF0071E3), Color(0xFF0A84FF), Color(0xFF5E5CE6)],
    stops: [0.0, 0.55, 1.0],
  );

  static const LinearGradient chromeSoft = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF0A84FF), Color(0xFF0068D6)],
  );

  static const LinearGradient sheen = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0x1F0071E3), Color(0x00FFFFFF)],
  );

  static const LinearGradient cardBorder = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFFFFFFF), Color(0xFFDCE3F2)],
  );

  static const LinearGradient scrim = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFFFBFCFF), Color(0xFFF1F4FA)],
  );

  static const LinearGradient origami = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF0071E3), Color(0xFF0A84FF)],
  );

  static const LinearGradient origamiSoft = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFE8F1FF), Color(0xFFF3EDFF)],
  );
}

/// Type scale tuned for the Sequoia Clarity light surfaces.
abstract final class StarsText {
  static const String _sans = 'Poppins';
  static const List<String> _sansFallback = <String>[
    'Segoe UI',
    'Roboto',
    'sans-serif',
  ];

  static const TextStyle wordmark = TextStyle(
    fontFamily: _sans,
    fontFamilyFallback: _sansFallback,
    fontSize: 34,
    height: 1.05,
    fontWeight: FontWeight.w700,
    letterSpacing: 10,
  );

  static const TextStyle display = TextStyle(
    fontFamily: _sans,
    fontFamilyFallback: _sansFallback,
    fontSize: 30,
    height: 1.12,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.9,
    color: StarsPalette.ink,
  );

  static const TextStyle headline = TextStyle(
    fontFamily: _sans,
    fontFamilyFallback: _sansFallback,
    fontSize: 22,
    height: 1.25,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.4,
    color: StarsPalette.ink,
  );

  static const TextStyle title = TextStyle(
    fontFamily: _sans,
    fontFamilyFallback: _sansFallback,
    fontSize: 15,
    height: 1.3,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.1,
    color: StarsPalette.ink,
  );

  static const TextStyle body = TextStyle(
    fontFamily: _sans,
    fontFamilyFallback: _sansFallback,
    fontSize: 13.5,
    height: 1.45,
    fontWeight: FontWeight.w400,
    color: StarsPalette.inkMuted,
  );

  static const TextStyle label = TextStyle(
    fontFamily: _sans,
    fontFamilyFallback: _sansFallback,
    fontSize: 12,
    height: 1.25,
    fontWeight: FontWeight.w500,
    letterSpacing: 0.1,
    color: StarsPalette.inkMuted,
  );

  static const TextStyle overline = TextStyle(
    fontFamily: _sans,
    fontFamilyFallback: _sansFallback,
    fontSize: 10.5,
    height: 1.2,
    fontWeight: FontWeight.w700,
    letterSpacing: 1.6,
    color: StarsPalette.inkFaint,
  );

  static const TextStyle mono = TextStyle(
    fontFamily: 'JetBrains Mono',
    fontFamilyFallback: <String>[
      'Consolas',
      'Menlo',
      'Roboto Mono',
      'monospace',
    ],
    fontSize: 12,
    height: 1.5,
    letterSpacing: 0.2,
    color: StarsPalette.inkMuted,
  );

  static const TextStyle numeric = TextStyle(
    fontFamily: _sans,
    fontFamilyFallback: _sansFallback,
    fontSize: 26,
    height: 1.0,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.6,
    color: StarsPalette.ink,
    fontFeatures: [FontFeature.tabularFigures()],
  );
}

ThemeData buildStarsTheme() {
  final ColorScheme scheme = const ColorScheme.light(
    primary: StarsPalette.primary,
    onPrimary: Colors.white,
    primaryContainer: Color(0xFFD7E6FF),
    onPrimaryContainer: Color(0xFF00315F),
    secondary: StarsPalette.secondary,
    onSecondary: Colors.white,
    secondaryContainer: Color(0xFFE6E4FF),
    onSecondaryContainer: Color(0xFF1B166B),
    tertiary: StarsPalette.tertiary,
    onTertiary: Colors.white,
    surface: StarsPalette.surface,
    onSurface: StarsPalette.ink,
    surfaceContainerHighest: StarsPalette.surfaceSunken,
    outline: StarsPalette.inkFaint,
    outlineVariant: StarsPalette.border,
    error: StarsPalette.absent,
    onError: Colors.white,
  );

  final TextTheme textTheme = TextTheme(
    displayLarge: StarsText.display,
    displayMedium: StarsText.display,
    headlineLarge: StarsText.headline,
    headlineMedium: StarsText.headline,
    headlineSmall: StarsText.headline,
    titleLarge: StarsText.title,
    titleMedium: StarsText.title,
    titleSmall: StarsText.title,
    bodyLarge: StarsText.body,
    bodyMedium: StarsText.body,
    bodySmall: StarsText.body,
    labelLarge: StarsText.label,
    labelMedium: StarsText.label,
    labelSmall: StarsText.label,
  );

  return ThemeData(
    useMaterial3: true,
    brightness: Brightness.light,
    colorScheme: scheme,
    fontFamily: 'Poppins',
    fontFamilyFallback: const <String>['Segoe UI', 'Roboto', 'sans-serif'],
    textTheme: textTheme,
    scaffoldBackgroundColor: StarsPalette.voidBlack,
    canvasColor: StarsPalette.voidBlack,
    splashFactory: InkSparkle.splashFactory,
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      centerTitle: false,
      foregroundColor: StarsPalette.ink,
      titleTextStyle: StarsText.title,
      iconTheme: IconThemeData(color: StarsPalette.ink),
    ),
    dividerTheme: const DividerThemeData(
      color: StarsPalette.border,
      thickness: 1,
      space: 1,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white.withValues(alpha: 0.86),
      hintStyle: StarsText.body.copyWith(color: StarsPalette.inkFaint),
      labelStyle: StarsText.label.copyWith(color: StarsPalette.inkMuted),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: StarsPalette.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: StarsPalette.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: StarsPalette.primary, width: 1.4),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: StarsPalette.primary,
        foregroundColor: Colors.white,
        minimumSize: const Size(0, 48),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        textStyle: StarsText.title.copyWith(color: Colors.white),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: StarsPalette.primary,
        textStyle: StarsText.label.copyWith(
          color: StarsPalette.primary,
          fontWeight: FontWeight.w600,
        ),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: Colors.white,
      contentTextStyle: StarsText.body.copyWith(color: StarsPalette.ink),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: StarsPalette.border),
      ),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
    ),
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: StarsPalette.primary,
      selectionColor: StarsPalette.primary.withValues(alpha: 0.20),
    ),
  );
}
