import 'package:flutter/material.dart';

import 'constants.dart';

/// Central light/dark design tokens for the studio.
///
/// Every widget resolves its colours through [AppTheme] / `Theme.of(context)`
/// so the dark mode toggle flips the entire interface consistently.
class AppTheme {
  AppTheme._();

  static const Color primaryNavy = Color(0xFF0F2744);
  static const Color accentGold = Color(0xFFB89146);
  static const Color surfaceLight = Color(0xFFF6F8FB);
  static const Color canvasBackdrop = Color(0xFFDDE3EC);
  static const Color borderSubtle = Color(0xFFD0D7E2);

  // Dark palette
  static const Color darkScaffold = Color(0xFF0C1420);
  static const Color darkSurface = Color(0xFF121C2A);
  static const Color darkSurfaceAlt = Color(0xFF182434);
  static const Color darkBorder = Color(0xFF273549);
  static const Color darkCanvasBackdrop = Color(0xFF080D15);
  static const Color darkAccentGold = Color(0xFFD9B36B);
  static const Color darkPrimary = Color(0xFF4C7DB3);

  /// Text colour used on paper previews (documents always stay light).
  static const Color paperInk = Color(0xFF1A1F29);

  static ThemeData lightTheme() {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: primaryNavy,
      primary: primaryNavy,
      secondary: accentGold,
      surface: Colors.white,
      brightness: Brightness.light,
    );

    return _baseTheme(
      colorScheme: colorScheme,
      scaffold: surfaceLight,
      canvas: canvasBackdrop,
      cardColor: Colors.white,
      border: borderSubtle,
    );
  }

  static ThemeData darkTheme() {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: primaryNavy,
      primary: darkPrimary,
      secondary: darkAccentGold,
      surface: darkSurface,
      brightness: Brightness.dark,
    ).copyWith(
      onSurface: const Color(0xFFE6EDF6),
      onSurfaceVariant: const Color(0xFFA9B7C9),
      outline: darkBorder,
      outlineVariant: const Color(0xFF1E2B3D),
    );

    return _baseTheme(
      colorScheme: colorScheme,
      scaffold: darkScaffold,
      canvas: darkCanvasBackdrop,
      cardColor: darkSurface,
      border: darkBorder,
      dark: true,
    );
  }

  static ThemeData _baseTheme({
    required ColorScheme colorScheme,
    required Color scaffold,
    required Color canvas,
    required Color cardColor,
    required Color border,
    bool dark = false,
  }) {
    final inputFill = dark ? darkSurfaceAlt : Colors.white;
    final Color outline = dark ? darkBorder : borderSubtle;

    return ThemeData(
      useMaterial3: true,
      brightness: colorScheme.brightness,
      colorScheme: colorScheme,
      canvasColor: canvas,
      // UI chrome uses Simplified Arabic; the bundled IBM Plex Sans Arabic is
      // kept as a fallback for the few signs it does not carry (⌘, ：, arrows).
      fontFamily: AppConstants.uiFontFamily,
      fontFamilyFallback: const [AppConstants.uiFontFallback],
      scaffoldBackgroundColor: scaffold,
      appBarTheme: AppBarTheme(
        backgroundColor: dark ? darkSurface : primaryNavy,
        foregroundColor: Colors.white,
        elevation: 0,
        centerTitle: false,
      ),
      cardTheme: CardThemeData(
        color: cardColor,
        elevation: 1,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: border, width: 0.8),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: dark ? darkAccentGold : primaryNavy,
          foregroundColor: dark ? darkScaffold : Colors.white,
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: dark ? darkAccentGold : primaryNavy,
          side: BorderSide(color: dark ? darkAccentGold : primaryNavy),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: dark ? darkAccentGold : primaryNavy,
        ),
      ),
      iconTheme: IconThemeData(
        color: dark ? const Color(0xFFCBD7E6) : Colors.black87,
      ),
      drawerTheme: DrawerThemeData(
        backgroundColor: dark ? darkSurface : Colors.white,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: dark ? darkSurface : Colors.white,
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: dark ? darkSurface : Colors.white,
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: dark ? darkSurfaceAlt : Colors.white,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: inputFill,
        isDense: true,
        hintStyle: TextStyle(
          color: dark ? const Color(0xFF7D8DA3) : Colors.black45,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(color: outline),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(color: outline),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(
            color: dark ? darkAccentGold : primaryNavy,
            width: 1.5,
          ),
        ),
      ),
      dividerTheme: DividerThemeData(
        color: outline,
        thickness: 1,
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? (dark ? darkAccentGold : Colors.white)
              : null,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? (dark ? darkPrimary : primaryNavy).withValues(alpha: 0.85)
              : null,
        ),
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: dark ? darkAccentGold : primaryNavy,
        thumbColor: dark ? darkAccentGold : primaryNavy,
        inactiveTrackColor:
            (dark ? darkAccentGold : primaryNavy).withValues(alpha: 0.22),
        overlayColor: (dark ? darkAccentGold : primaryNavy)
            .withValues(alpha: 0.12),
        valueIndicatorColor: dark ? darkAccentGold : primaryNavy,
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: dark ? darkAccentGold : primaryNavy,
        linearTrackColor: (dark ? darkBorder : borderSubtle),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: dark ? darkSurfaceAlt : const Color(0xFFF8FAFC),
        side: BorderSide(color: outline),
        labelStyle: TextStyle(
          color: dark ? const Color(0xFFDCE5F0) : Colors.black87,
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: dark ? darkSurfaceAlt : primaryNavy,
        contentTextStyle: const TextStyle(
          fontFamily: AppConstants.uiFontFamily,
          fontFamilyFallback: [AppConstants.uiFontFallback],
          color: Colors.white,
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: dark ? darkAccentGold : accentGold,
        foregroundColor: dark ? darkScaffold : Colors.white,
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: dark ? darkSurfaceAlt : const Color(0xFF263238),
          borderRadius: BorderRadius.circular(6),
        ),
        textStyle: const TextStyle(
          fontFamily: AppConstants.uiFontFamily,
          fontFamilyFallback: [AppConstants.uiFontFallback],
          fontSize: 12,
          color: Colors.white,
        ),
      ),
      listTileTheme: ListTileThemeData(
        iconColor: dark ? const Color(0xFFA9B7C9) : Colors.black54,
        textColor: dark ? const Color(0xFFE6EDF6) : Colors.black87,
      ),
    );
  }
}

/// Convenience helpers so widgets never hardcode black/white literals that
/// would break the dark theme.
extension AppThemeContext on BuildContext {
  bool get isDark => Theme.of(this).brightness == Brightness.dark;
  AppThemeColors get appColors => AppThemeColors.of(this);
}

class AppThemeColors {
  const AppThemeColors({
    required this.dark,
    required this.surface,
    required this.surfaceAlt,
    required this.border,
    required this.secondaryText,
    required this.canvasBackdrop,
    required this.toolbar,
    required this.accent,
    required this.primary,
    required this.subtleFill,
  });

  final bool dark;
  final Color surface;
  final Color surfaceAlt;
  final Color border;
  final Color secondaryText;
  final Color canvasBackdrop;
  final Color toolbar;
  final Color accent;
  final Color primary;
  final Color subtleFill;

  static AppThemeColors of(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    if (dark) {
      return const AppThemeColors(
        dark: true,
        surface: AppTheme.darkSurface,
        surfaceAlt: AppTheme.darkSurfaceAlt,
        border: AppTheme.darkBorder,
        secondaryText: Color(0xFFA9B7C9),
        canvasBackdrop: AppTheme.darkCanvasBackdrop,
        toolbar: AppTheme.darkSurface,
        accent: AppTheme.darkAccentGold,
        primary: AppTheme.darkPrimary,
        subtleFill: Color(0xFF1B2839),
      );
    }
    return const AppThemeColors(
      dark: false,
      surface: Colors.white,
      surfaceAlt: Color(0xFFF8FAFC),
      border: AppTheme.borderSubtle,
      secondaryText: Color(0xFF5B6674),
      canvasBackdrop: AppTheme.canvasBackdrop,
      toolbar: Colors.white,
      accent: AppTheme.accentGold,
      primary: AppTheme.primaryNavy,
      subtleFill: Color(0xFFF0F4FA),
    );
  }
}
