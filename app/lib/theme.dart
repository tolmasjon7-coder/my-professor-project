import 'package:material_ui/material_ui.dart';

/// Design tokens for English with me: warm neutral surfaces, white rounded
/// cards with soft shadows, a vivid orange accent and an ink-navy text colour.
abstract final class AppColors {
  static const accent = Color(0xFFF26B1D);
  static const accentSoft = Color(0xFFFFE9DB);
  static const accentInk = Color(0xFF8A3A0B);
  static const ink = Color(0xFF15171C);
  static const inkSoft = Color(0xFF2A3147);
  static const muted = Color(0xFF6B6F7A);
  static const line = Color(0xFFE7E4DF);
  static const background = Color(0xFFF3F1ED);
  static const card = Colors.white;
  static const cardSunken = Color(0xFFF7F5F2);
  static const cool = Color(0xFFEDF0F5);
  static const lilac = Color(0xFFEDE6FA);
  static const success = Color(0xFF17A673);
  static const successSoft = Color(0xFFDDF5EB);
  static const error = Color(0xFFE5484D);
  static const errorSoft = Color(0xFFFDE3E3);

  static const darkBackground = Color(0xFF111215);
  static const darkCard = Color(0xFF1B1D22);
  static const darkSunken = Color(0xFF23262C);
  static const darkLine = Color(0xFF2E3138);

  /// Warm "sky" gradient used for hero cards.
  static const heroGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFFFC9A3), Color(0xFFF7A97E), Color(0xFFD9C6F2)],
    stops: [0, 0.45, 1],
  );

  static const darkHeroGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF5A2A14), Color(0xFF3A2433), Color(0xFF26243E)],
  );

  /// Soft peach-to-lilac wash for page backgrounds on wide screens.
  static const pageWash = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFFF3F1ED), Color(0xFFF6EEE9), Color(0xFFF7E5DA)],
  );
}

const _radius = 22.0;

ThemeData buildTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final scheme = ColorScheme(
    brightness: brightness,
    primary: AppColors.accent,
    onPrimary: Colors.white,
    primaryContainer: dark ? const Color(0xFF3D2214) : AppColors.accentSoft,
    onPrimaryContainer: dark ? const Color(0xFFFFC7A6) : AppColors.accentInk,
    secondary: AppColors.inkSoft,
    onSecondary: Colors.white,
    secondaryContainer: dark ? AppColors.darkSunken : AppColors.cool,
    onSecondaryContainer: dark ? const Color(0xFFD5DAE6) : AppColors.inkSoft,
    tertiary: const Color(0xFF7B61C9),
    onTertiary: Colors.white,
    tertiaryContainer: dark ? const Color(0xFF2B2540) : AppColors.lilac,
    onTertiaryContainer: dark ? const Color(0xFFE2D9FF) : const Color(0xFF3E2F78),
    error: AppColors.error,
    onError: Colors.white,
    errorContainer: dark ? const Color(0xFF3C1D1F) : AppColors.errorSoft,
    onErrorContainer: dark ? const Color(0xFFFFB4B4) : const Color(0xFF8C1D22),
    surface: dark ? AppColors.darkCard : AppColors.card,
    onSurface: dark ? const Color(0xFFF1F1F3) : AppColors.ink,
    onSurfaceVariant: dark ? const Color(0xFFA2A6B0) : AppColors.muted,
    surfaceContainerLowest: dark ? AppColors.darkBackground : Colors.white,
    surfaceContainerLow: dark ? AppColors.darkCard : AppColors.cardSunken,
    surfaceContainer: dark ? AppColors.darkSunken : AppColors.cardSunken,
    surfaceContainerHigh: dark ? AppColors.darkSunken : AppColors.cardSunken,
    surfaceContainerHighest: dark ? AppColors.darkLine : AppColors.line,
    outline: dark ? const Color(0xFF4A4E57) : const Color(0xFFD4D0C9),
    outlineVariant: dark ? AppColors.darkLine : AppColors.line,
    shadow: Colors.black,
    inverseSurface: dark ? Colors.white : AppColors.ink,
    onInverseSurface: dark ? AppColors.ink : Colors.white,
  );

  final base = ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    fontFamily: 'Inter',
    scaffoldBackgroundColor:
        dark ? AppColors.darkBackground : AppColors.background,
  );

  final text = base.textTheme.copyWith(
    displaySmall: base.textTheme.displaySmall
        ?.copyWith(fontWeight: FontWeight.w700, letterSpacing: -1.2),
    headlineMedium: base.textTheme.headlineMedium
        ?.copyWith(fontWeight: FontWeight.w700, letterSpacing: -0.8),
    headlineSmall: base.textTheme.headlineSmall
        ?.copyWith(fontWeight: FontWeight.w700, letterSpacing: -0.6),
    titleLarge: base.textTheme.titleLarge
        ?.copyWith(fontWeight: FontWeight.w600, letterSpacing: -0.4),
    titleMedium: base.textTheme.titleMedium
        ?.copyWith(fontWeight: FontWeight.w600, letterSpacing: -0.2),
    titleSmall: base.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
    bodyLarge: base.textTheme.bodyLarge?.copyWith(letterSpacing: -0.1),
    labelLarge: base.textTheme.labelLarge
        ?.copyWith(fontWeight: FontWeight.w600, letterSpacing: 0),
  );

  final pill = WidgetStatePropertyAll<OutlinedBorder>(
      const StadiumBorder());
  const padding = WidgetStatePropertyAll(
      EdgeInsets.symmetric(horizontal: 22, vertical: 14));

  return base.copyWith(
    textTheme: text,
    appBarTheme: AppBarTheme(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      foregroundColor: scheme.onSurface,
      titleTextStyle: text.titleLarge?.copyWith(color: scheme.onSurface),
    ),
    cardTheme: CardThemeData(
      color: scheme.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      margin: const EdgeInsets.symmetric(vertical: 6),
      shadowColor: Colors.black.withValues(alpha: 0.06),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(_radius),
        side: BorderSide(color: scheme.outlineVariant.withValues(alpha: 0.6)),
      ),
    ),
    listTileTheme: ListTileThemeData(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(_radius)),
      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
      titleTextStyle: text.titleMedium?.copyWith(color: scheme.onSurface),
      subtitleTextStyle:
          text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
      iconColor: scheme.onSurfaceVariant,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: ButtonStyle(
        shape: pill,
        padding: padding,
        textStyle: WidgetStatePropertyAll(text.labelLarge),
        elevation: const WidgetStatePropertyAll(0),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: ButtonStyle(
        shape: pill,
        padding: padding,
        textStyle: WidgetStatePropertyAll(text.labelLarge),
        foregroundColor: WidgetStatePropertyAll(scheme.onSurface),
        side: WidgetStatePropertyAll(BorderSide(color: scheme.outline)),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: ButtonStyle(
        shape: pill,
        textStyle: WidgetStatePropertyAll(text.labelLarge),
      ),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        shape: pill,
        side: WidgetStatePropertyAll(
            BorderSide(color: scheme.outlineVariant, width: 1.2)),
        backgroundColor: WidgetStateProperty.resolveWith((s) =>
            s.contains(WidgetState.selected) ? scheme.primary : scheme.surface),
        foregroundColor: WidgetStateProperty.resolveWith((s) =>
            s.contains(WidgetState.selected) ? Colors.white : scheme.onSurface),
        iconColor: const WidgetStatePropertyAll(Colors.white),
        textStyle: WidgetStatePropertyAll(text.labelLarge),
        padding: const WidgetStatePropertyAll(
            EdgeInsets.symmetric(horizontal: 12, vertical: 12)),
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: scheme.surface,
      side: BorderSide(color: scheme.outlineVariant),
      shape: const StadiumBorder(),
      labelStyle: text.bodyMedium?.copyWith(color: scheme.onSurface),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: scheme.surfaceContainerLow,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: scheme.outlineVariant),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: scheme.outlineVariant),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: scheme.primary, width: 1.6),
      ),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: scheme.primary,
      linearTrackColor: scheme.primaryContainer,
      linearMinHeight: 6,
      borderRadius: BorderRadius.circular(6),
    ),
    dividerTheme: DividerThemeData(color: scheme.outlineVariant, space: 20),
    radioTheme: RadioThemeData(
      fillColor: WidgetStateProperty.resolveWith((s) =>
          s.contains(WidgetState.selected) ? scheme.primary : scheme.outline),
    ),
    checkboxTheme: CheckboxThemeData(
      fillColor: WidgetStateProperty.resolveWith((s) =>
          s.contains(WidgetState.selected) ? scheme.primary : null),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
    ),
    expansionTileTheme: const ExpansionTileThemeData(
      shape: Border(),
      collapsedShape: Border(),
    ),
    pageTransitionsTheme: const PageTransitionsTheme(builders: {
      TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
      TargetPlatform.windows: FadeForwardsPageTransitionsBuilder(),
    }),
  );
}

/// A soft drop shadow used under floating elements and hero cards.
List<BoxShadow> softShadow(BuildContext context, {double strength = 1}) {
  final dark = Theme.of(context).brightness == Brightness.dark;
  return [
    BoxShadow(
      color: Colors.black.withValues(alpha: (dark ? 0.35 : 0.07) * strength),
      blurRadius: 24,
      offset: const Offset(0, 10),
    ),
  ];
}
