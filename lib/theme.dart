import 'package:material_ui/material_ui.dart';

/// Festive Hanukkah palette: deep blue, gold and warm white.
class AppColors {
  static const blue = Color(0xFF1A3A8F);
  static const deepBlue = Color(0xFF0F2563);
  static const gold = Color(0xFFE0A800);
  static const lightGold = Color(0xFFFFE9A8);
  static const warmWhite = Color(0xFFFFF8E7);
  static const ink = Color(0xFF14213D);

  /// Kept for existing call sites: the app background is warm white.
  static const background = warmWhite;
}

ThemeData buildAppTheme() {
  final scheme =
      ColorScheme.fromSeed(
        seedColor: AppColors.blue,
        primary: AppColors.blue,
        onPrimary: Colors.white,
        secondary: AppColors.gold,
        onSecondary: AppColors.ink,
        surface: AppColors.warmWhite,
        onSurface: AppColors.ink,
      ).copyWith(
        secondaryContainer: AppColors.lightGold,
        onSecondaryContainer: AppColors.ink,
        surfaceTint: Colors.transparent,
      );

  // Custom text styles derive from the theme's text styles so they keep the
  // platform font family (and its Hebrew fallback) instead of a bare
  // TextStyle that inherits no family.
  final text = ThemeData(colorScheme: scheme).textTheme;

  final rounded = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(16),
  );

  return ThemeData(
    colorScheme: scheme,
    scaffoldBackgroundColor: AppColors.warmWhite,
    appBarTheme: AppBarTheme(
      backgroundColor: AppColors.blue,
      foregroundColor: Colors.white,
      centerTitle: true,
      elevation: 0,
      titleTextStyle: text.titleLarge!.copyWith(
        color: Colors.white,
        fontSize: 22,
        fontWeight: FontWeight.bold,
      ),
      iconTheme: const IconThemeData(color: AppColors.gold),
      actionsIconTheme: const IconThemeData(color: AppColors.gold),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(64, 56),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        textStyle: text.labelLarge!.copyWith(
          fontSize: 18,
          fontWeight: FontWeight.bold,
        ),
        shape: rounded,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(64, 48),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        side: const BorderSide(color: AppColors.blue, width: 1.5),
        shape: rounded,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(foregroundColor: AppColors.blue),
    ),
    cardTheme: CardThemeData(
      color: Colors.white,
      elevation: 1,
      shadowColor: AppColors.deepBlue.withValues(alpha: 0.25),
      shape: rounded,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.gold, width: 2),
      ),
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(
      color: AppColors.gold,
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: AppColors.deepBlue,
      contentTextStyle: text.bodyLarge!.copyWith(
        color: Colors.white,
        fontSize: 16,
      ),
      // Fixed so it never floats over the bottom guide-override button.
      behavior: SnackBarBehavior.fixed,
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: AppColors.warmWhite,
      shape: rounded,
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: AppColors.warmWhite,
    ),
    chipTheme: ChipThemeData(
      selectedColor: AppColors.lightGold,
      side: const BorderSide(color: AppColors.blue),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    ),
    sliderTheme: const SliderThemeData(
      activeTrackColor: AppColors.blue,
      thumbColor: AppColors.gold,
    ),
  );
}
