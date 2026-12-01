import 'package:flutter/material.dart';

/// Palet Academic Blue (docs/phases/design.md §2). Proporsi 60/30/10: biru hanya aksen.
class AppColors {
  AppColors._();
  static const primary = Color(0xFF2563EB);
  static const primaryDark = Color(0xFF1E40AF);
  static const primaryLight = Color(0xFFDBEAFE);
  static const background = Color(0xFFF8FAFC);
  static const surface = Color(0xFFFFFFFF);
  static const textPrimary = Color(0xFF0F172A);
  static const textSecondary = Color(0xFF64748B);
  static const border = Color(0xFFE2E8F0);
  static const success = Color(0xFF16A34A);
  static const warning = Color(0xFFF59E0B);
  static const error = Color(0xFFDC2626);
}

/// Spasi kelipatan 4/8 (design.md §4).
class AppSpacing {
  AppSpacing._();
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 24;
  static const double xxl = 32;
}

class AppRadius {
  AppRadius._();
  static const double card = 16;
  static const double button = 12;
  static const double input = 12;
}

/// Hierarki tipografi (design.md §3): Manrope untuk heading/tombol/navigasi, IBM Plex Sans untuk isi.
class AppText {
  AppText._();
  static const pageHeading = TextStyle(fontFamily: 'Manrope', fontSize: 24, fontWeight: FontWeight.w700, color: AppColors.textPrimary, height: 1.25);
  static const sectionHeading = TextStyle(fontFamily: 'Manrope', fontSize: 18, fontWeight: FontWeight.w700, color: AppColors.textPrimary, height: 1.3);
  static const cardHeading = TextStyle(fontFamily: 'Manrope', fontSize: 16, fontWeight: FontWeight.w600, color: AppColors.textPrimary, height: 1.3);
  static const body = TextStyle(fontFamily: 'IBMPlexSans', fontSize: 14, fontWeight: FontWeight.w400, color: AppColors.textPrimary, height: 1.45);
  static const bodyMedium = TextStyle(fontFamily: 'IBMPlexSans', fontSize: 14, fontWeight: FontWeight.w500, color: AppColors.textPrimary, height: 1.45);
  static const support = TextStyle(fontFamily: 'IBMPlexSans', fontSize: 12, fontWeight: FontWeight.w400, color: AppColors.textSecondary, height: 1.4);
  static const button = TextStyle(fontFamily: 'Manrope', fontSize: 14, fontWeight: FontWeight.w600);
  static const navigation = TextStyle(fontFamily: 'Manrope', fontSize: 12, fontWeight: FontWeight.w500);
}

/// Bayangan sangat tipis untuk kartu (design.md §4).
const List<BoxShadow> subtleShadow = [
  BoxShadow(color: Color(0x0A0F172A), blurRadius: 12, offset: Offset(0, 2)),
];

class AppTheme {
  AppTheme._();
  // Alias lama: dipakai layar yang belum dirombak; nilai mengikuti AppColors.
  static const background = AppColors.background;
  static const surface = AppColors.surface;
  static const border = AppColors.border;
  static const textPrimary = AppColors.textPrimary;
  static const textSecondary = AppColors.textSecondary;
  static const accent = AppColors.primary;
  static const success = AppColors.success;
  static const error = AppColors.error;

  static ThemeData get light {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: AppColors.primary,
      brightness: Brightness.light,
      primary: AppColors.primary,
      onPrimary: Colors.white,
      primaryContainer: AppColors.primaryLight,
      onPrimaryContainer: AppColors.primaryDark,
      surface: AppColors.surface,
      onSurface: AppColors.textPrimary,
      error: AppColors.error,
      outline: AppColors.border,
    );
    final buttonShape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.button));
    final inputBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(AppRadius.input),
      borderSide: const BorderSide(color: AppColors.border),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: AppColors.background,
      fontFamily: 'IBMPlexSans',
      dividerColor: AppColors.border,
      dividerTheme: const DividerThemeData(color: AppColors.border, thickness: 1, space: 1),
      textTheme: const TextTheme(
        headlineSmall: AppText.pageHeading,
        titleLarge: AppText.sectionHeading,
        titleMedium: AppText.cardHeading,
        bodyLarge: AppText.body,
        bodyMedium: AppText.body,
        bodySmall: AppText.support,
        labelLarge: AppText.button,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.background,
        foregroundColor: AppColors.textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: AppText.sectionHeading,
      ),
      cardTheme: const CardThemeData(
        color: AppColors.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(AppRadius.card)),
          side: BorderSide(color: AppColors.border),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.surface,
        contentPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: 14),
        hintStyle: AppText.body.copyWith(color: AppColors.textSecondary),
        border: inputBorder,
        enabledBorder: inputBorder,
        focusedBorder: inputBorder.copyWith(borderSide: const BorderSide(color: AppColors.primary, width: 1.5)),
        errorBorder: inputBorder.copyWith(borderSide: const BorderSide(color: AppColors.error)),
        focusedErrorBorder: inputBorder.copyWith(borderSide: const BorderSide(color: AppColors.error, width: 1.5)),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          minimumSize: const Size.fromHeight(48),
          shape: buttonShape,
          elevation: 0,
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.white,
          disabledBackgroundColor: AppColors.primaryLight,
          textStyle: AppText.button,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size.fromHeight(48),
          shape: buttonShape,
          foregroundColor: AppColors.primary,
          side: const BorderSide(color: AppColors.border),
          textStyle: AppText.button,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: AppColors.primary, textStyle: AppText.button),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppColors.textPrimary,
        contentTextStyle: AppText.body.copyWith(color: Colors.white),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.button)),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.card)),
        titleTextStyle: AppText.sectionHeading,
        contentTextStyle: AppText.body,
      ),
      bottomSheetTheme: const BottomSheetThemeData(backgroundColor: AppColors.surface, showDragHandle: false),
      progressIndicatorTheme: const ProgressIndicatorThemeData(color: AppColors.primary),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) => states.contains(WidgetState.selected) ? Colors.white : null),
        trackColor: WidgetStateProperty.resolveWith((states) => states.contains(WidgetState.selected) ? AppColors.primary : null),
      ),
    );
  }
}
