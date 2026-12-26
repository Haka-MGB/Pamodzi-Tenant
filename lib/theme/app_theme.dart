import 'package:flutter/material.dart';

/// Meaning colours, each with a soft background. Text colours keep a readable
/// contrast on their own background in both themes.
class Tones extends ThemeExtension<Tones> {
  const Tones({required this.success, required this.successSoft, required this.warning, required this.warningSoft,
      required this.danger, required this.dangerSoft, required this.info, required this.infoSoft});
  final Color success, successSoft, warning, warningSoft, danger, dangerSoft, info, infoSoft;

  static const light = Tones(
    success: Color(0xFF1F5C41), successSoft: Color(0xFFE4EFE8),
    warning: Color(0xFF7A4F06), warningSoft: Color(0xFFF8EDD6),
    danger: Color(0xFF9C3F22), dangerSoft: Color(0xFFF8E6DF),
    info: Color(0xFF255C93), infoSoft: Color(0xFFE4EEF8),
  );
  static const dark = Tones(
    success: Color(0xFF7FD3AA), successSoft: Color(0xFF1F3A2E),
    warning: Color(0xFFF0C060), warningSoft: Color(0xFF3A2F18),
    danger: Color(0xFFF09A7C), dangerSoft: Color(0xFF3D241C),
    info: Color(0xFF93C2EE), infoSoft: Color(0xFF1C2E40),
  );

  static Tones of(BuildContext context) => Theme.of(context).extension<Tones>()!;

  @override
  Tones copyWith() => this;

  @override
  Tones lerp(Tones? other, double t) => other == null || t < 0.5 ? this : other;
}

ThemeData pamodziTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final background = dark ? const Color(0xFF111816) : const Color(0xFFF5F3EF);
  final surface = dark ? const Color(0xFF1B2421) : const Color(0xFFFFFFFF);
  final border = dark ? const Color(0xFF2C3A36) : const Color(0xFFE5DFD3);
  final text = dark ? const Color(0xFFEEF0EA) : const Color(0xFF1E2A2A);
  final muted = dark ? const Color(0xFFA9BBA6) : const Color(0xFF56665A);
  final green = dark ? const Color(0xFF6CC79B) : const Color(0xFF2D6A4F);
  final tones = dark ? Tones.dark : Tones.light;

  final scheme = ColorScheme(
    brightness: brightness,
    primary: green,
    onPrimary: dark ? const Color(0xFF07251A) : Colors.white,
    primaryContainer: tones.successSoft,
    onPrimaryContainer: tones.success,
    secondary: green,
    onSecondary: dark ? const Color(0xFF07251A) : Colors.white,
    secondaryContainer: tones.successSoft,
    onSecondaryContainer: tones.success,
    error: tones.danger,
    onError: dark ? const Color(0xFF3D1408) : Colors.white,
    errorContainer: tones.dangerSoft,
    onErrorContainer: tones.danger,
    surface: surface,
    onSurface: text,
    onSurfaceVariant: muted,
    outline: dark ? const Color(0xFF6F857A) : const Color(0xFF8A8474),
    outlineVariant: border,
  );

  const radius = BorderRadius.all(Radius.circular(12));
  OutlineInputBorder field(Color color, [double width = 1.5]) =>
      OutlineInputBorder(borderRadius: radius, borderSide: BorderSide(color: color, width: width));
  const shape = RoundedRectangleBorder(borderRadius: radius);
  const buttonText = TextStyle(fontFamily: 'Inter', fontSize: 15, fontWeight: FontWeight.w700);

  final base = ThemeData(brightness: brightness, fontFamily: 'Inter', colorScheme: scheme, useMaterial3: true);
  final t = base.textTheme.apply(bodyColor: text, displayColor: text);
  return base.copyWith(
    scaffoldBackgroundColor: background,
    extensions: [tones],
    textTheme: t.copyWith(
      displaySmall: t.displaySmall?.copyWith(fontSize: 36, fontWeight: FontWeight.w800, letterSpacing: -1),
      headlineMedium: t.headlineMedium?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -0.6),
      headlineSmall: t.headlineSmall?.copyWith(fontSize: 22, fontWeight: FontWeight.w800, letterSpacing: -0.4),
      titleLarge: t.titleLarge?.copyWith(fontSize: 18, fontWeight: FontWeight.w700),
      titleMedium: t.titleMedium?.copyWith(fontSize: 15, fontWeight: FontWeight.w700),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: surface,
      foregroundColor: text,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      shape: Border(bottom: BorderSide(color: border)),
      titleTextStyle: TextStyle(fontFamily: 'Inter', fontSize: 18, fontWeight: FontWeight.w700, color: text),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: surface,
      surfaceTintColor: Colors.transparent,
      indicatorColor: tones.successSoft,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: surface,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
      border: field(border),
      enabledBorder: field(border),
      focusedBorder: field(green, 2),
      errorBorder: field(tones.danger),
      focusedErrorBorder: field(tones.danger, 2),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(minimumSize: const Size(64, 52), shape: shape, textStyle: buttonText),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(minimumSize: const Size(64, 52), shape: shape, side: BorderSide(color: border, width: 1.5), textStyle: buttonText),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(minimumSize: const Size(48, 48), textStyle: buttonText.copyWith(fontSize: 14)),
    ),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating, shape: shape),
    dividerTheme: DividerThemeData(color: border, space: 1),
  );
}
