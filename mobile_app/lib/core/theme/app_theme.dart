import 'package:flutter/material.dart';

/// Palet Design System v2 (docs/DESIGN_SYSTEM.md §3): kertas hangat, tinta navy, aksen amber.
/// Kontras teks ≥ 4.5:1 dan tepi input ≥ 3:1 sudah dihitung di dokumen.
class AppColors {
  AppColors._();

  // Netral (± 90% layar).
  static const paper = Color(0xFFF6F5F1);
  static const surface = Color(0xFFFFFFFF);
  static const surfaceSunken = Color(0xFFEFEDE8);
  static const ink = Color(0xFF1B1F24);
  static const inkMuted = Color(0xFF565B63);
  // Hanya untuk elemen nonaktif (dikecualikan dari aturan kontras).
  static const inkDisabled = Color(0xFF868B92);
  // Garis pemisah dekoratif; tepi kontrol wajib memakai `outline`.
  static const hairline = Color(0xFFDEDBD3);
  static const outline = Color(0xFF8C8F94);

  // Merek dan aksen (± 10%).
  static const navy = Color(0xFF1E3A5F);
  static const navyPressed = Color(0xFF152B47);
  static const navySoft = Color(0xFFE4EAF1);
  static const amber = Color(0xFFB45309);
  static const amberSoft = Color(0xFFFBF1E4);

  // Semantik.
  static const success = Color(0xFF15803D);
  static const danger = Color(0xFFB42318);
}

/// Spasi kelipatan 4 (DESIGN_SYSTEM.md §5).
class AppSpacing {
  AppSpacing._();
  static const double s4 = 4;
  static const double s8 = 8;
  static const double s12 = 12;
  static const double s16 = 16;
  static const double s20 = 20;
  static const double s24 = 24;
  static const double s32 = 32;
  static const double s48 = 48;

  /// Jarak tepi kiri-kanan halaman.
  static const double gutter = s20;

  /// Jarak antarbagian.
  static const double section = s32;
}

/// Radius lebih tegas daripada versi lama (DESIGN_SYSTEM.md §5).
class AppRadius {
  AppRadius._();
  static const double sm = 6;
  static const double md = 8;
  static const double lg = 12;
}

/// Keluarga font yang di-bundle di assets/fonts (OFL).
class AppFonts {
  AppFonts._();
  static const display = 'CrimsonPro';
  static const ui = 'AtkinsonNext';
  static const mono = 'AtkinsonMono';
}

/// Skala tipografi basis 16 (DESIGN_SYSTEM.md §4).
class AppText {
  AppText._();

  // Serif hanya untuk ukuran ≥ 22.
  static const display = TextStyle(fontFamily: AppFonts.display, fontSize: 28, height: 34 / 28, fontWeight: FontWeight.w600, color: AppColors.ink);
  static const title = TextStyle(fontFamily: AppFonts.display, fontSize: 22, height: 28 / 22, fontWeight: FontWeight.w600, color: AppColors.ink);

  static const heading = TextStyle(fontFamily: AppFonts.ui, fontSize: 18, height: 24 / 18, fontWeight: FontWeight.w700, color: AppColors.ink);
  static const bodyStrong = TextStyle(fontFamily: AppFonts.ui, fontSize: 16, height: 24 / 16, fontWeight: FontWeight.w600, color: AppColors.ink);
  static const body = TextStyle(fontFamily: AppFonts.ui, fontSize: 16, height: 24 / 16, fontWeight: FontWeight.w400, color: AppColors.ink);
  static const label = TextStyle(fontFamily: AppFonts.ui, fontSize: 14, height: 20 / 14, fontWeight: FontWeight.w500, color: AppColors.ink);
  static const caption = TextStyle(fontFamily: AppFonts.ui, fontSize: 13, height: 18 / 13, fontWeight: FontWeight.w400, color: AppColors.inkMuted);
  static const overline = TextStyle(fontFamily: AppFonts.ui, fontSize: 12, height: 16 / 12, fontWeight: FontWeight.w600, letterSpacing: 0.6, color: AppColors.inkMuted);

  // Data akademik (NIM, NIP, kode MK, IPK, jam): angka tabular.
  static const data = TextStyle(fontFamily: AppFonts.mono, fontSize: 15, height: 22 / 15, fontWeight: FontWeight.w500, color: AppColors.ink, fontFeatures: [FontFeature.tabularFigures()]);
  // Data kecil sekunder: kode MK, SKS, ukuran file, waktu di baris meta.
  static const dataCaption = TextStyle(fontFamily: AppFonts.mono, fontSize: 13, height: 18 / 13, fontWeight: FontWeight.w400, color: AppColors.inkMuted, fontFeatures: [FontFeature.tabularFigures()]);
  static const dataLarge = TextStyle(fontFamily: AppFonts.mono, fontSize: 28, height: 32 / 28, fontWeight: FontWeight.w500, color: AppColors.ink, fontFeatures: [FontFeature.tabularFigures()]);

  static const button = TextStyle(fontFamily: AppFonts.ui, fontSize: 14, height: 20 / 14, fontWeight: FontWeight.w600);

  // Varian teks isi untuk nilai dan judul menu.
  static const bodyMedium = TextStyle(fontFamily: AppFonts.ui, fontSize: 16, height: 24 / 16, fontWeight: FontWeight.w500, color: AppColors.ink);
  static const support = caption;
  // Label tab navigasi bawah.
  static const navigation = TextStyle(fontFamily: AppFonts.ui, fontSize: 13, height: 18 / 13, fontWeight: FontWeight.w500);
}

/// Bayangan hanya untuk lapisan melayang: bottom sheet, dialog, snackbar.
const List<BoxShadow> floatingShadow = [
  BoxShadow(color: Color(0x1F1B1F24), blurRadius: 24, offset: Offset(0, 8)),
];

/// Durasi gerak bersama (DESIGN_SYSTEM.md §8).
class AppMotion {
  AppMotion._();
  static const fast = Duration(milliseconds: 100);
  static const base = Duration(milliseconds: 200);
  static const pageEnter = Duration(milliseconds: 280);
  static const pageExit = Duration(milliseconds: 200);
}

class AppTheme {
  AppTheme._();
  // Semua peran diisi eksplisit (tanpa fromSeed) agar Material tidak menurunkan warna di luar palet.
  static const colorScheme = ColorScheme(
    brightness: Brightness.light,
    primary: AppColors.navy,
    onPrimary: Colors.white,
    primaryContainer: AppColors.navySoft,
    onPrimaryContainer: AppColors.navy,
    secondary: AppColors.amber,
    onSecondary: Colors.white,
    secondaryContainer: AppColors.amberSoft,
    onSecondaryContainer: AppColors.amber,
    tertiary: AppColors.navy,
    onTertiary: Colors.white,
    error: AppColors.danger,
    onError: Colors.white,
    errorContainer: Color(0xFFFBEAE8),
    onErrorContainer: AppColors.danger,
    surface: AppColors.surface,
    onSurface: AppColors.ink,
    onSurfaceVariant: AppColors.inkMuted,
    surfaceContainerLowest: AppColors.surface,
    surfaceContainerLow: AppColors.paper,
    surfaceContainer: AppColors.surfaceSunken,
    surfaceContainerHigh: AppColors.surfaceSunken,
    surfaceContainerHighest: AppColors.surfaceSunken,
    outline: AppColors.outline,
    outlineVariant: AppColors.hairline,
    shadow: AppColors.ink,
    scrim: Color(0x991B1F24),
    inverseSurface: AppColors.ink,
    onInverseSurface: Colors.white,
    inversePrimary: AppColors.navySoft,
    surfaceTint: Colors.transparent,
  );

  static ThemeData get light {
    final controlShape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.md));
    final groupShape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.lg));
    final inputBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(AppRadius.md),
      borderSide: const BorderSide(color: AppColors.outline),
    );
    bool selected(Set<WidgetState> states) => states.contains(WidgetState.selected);
    bool disabled(Set<WidgetState> states) => states.contains(WidgetState.disabled);

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: AppColors.paper,
      canvasColor: AppColors.paper,
      fontFamily: AppFonts.ui,
      dividerColor: AppColors.hairline,
      splashFactory: InkRipple.splashFactory,
      dividerTheme: const DividerThemeData(color: AppColors.hairline, thickness: 1, space: 1),
      iconTheme: const IconThemeData(color: AppColors.ink, size: 24),
      textTheme: const TextTheme(
        displaySmall: AppText.display,
        headlineSmall: AppText.title,
        titleLarge: AppText.heading,
        titleMedium: AppText.bodyStrong,
        titleSmall: AppText.label,
        bodyLarge: AppText.body,
        bodyMedium: AppText.body,
        bodySmall: AppText.caption,
        labelLarge: AppText.button,
        labelMedium: AppText.label,
        labelSmall: AppText.overline,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.paper,
        foregroundColor: AppColors.ink,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: AppText.title,
        iconTheme: IconThemeData(color: AppColors.ink, size: 24),
      ),
      cardTheme: const CardThemeData(
        color: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(AppRadius.lg)),
          side: BorderSide(color: AppColors.hairline),
        ),
      ),
      listTileTheme: const ListTileThemeData(
        iconColor: AppColors.inkMuted,
        textColor: AppColors.ink,
        contentPadding: EdgeInsets.symmetric(horizontal: AppSpacing.s16),
        minVerticalPadding: 14,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.surface,
        // Tinggi field ± 52: teks 24 + padding 2 × 14.
        contentPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.s16, vertical: 14),
        hintStyle: AppText.body.copyWith(color: AppColors.inkMuted),
        labelStyle: AppText.label,
        helperStyle: AppText.caption,
        errorStyle: AppText.caption.copyWith(color: AppColors.danger),
        prefixIconColor: AppColors.inkMuted,
        suffixIconColor: AppColors.inkMuted,
        border: inputBorder,
        enabledBorder: inputBorder,
        disabledBorder: inputBorder.copyWith(borderSide: const BorderSide(color: AppColors.hairline)),
        focusedBorder: inputBorder.copyWith(borderSide: const BorderSide(color: AppColors.navy, width: 2)),
        errorBorder: inputBorder.copyWith(borderSide: const BorderSide(color: AppColors.danger)),
        focusedErrorBorder: inputBorder.copyWith(borderSide: const BorderSide(color: AppColors.danger, width: 2)),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          minimumSize: const Size.fromHeight(48),
          shape: controlShape,
          elevation: 0,
          foregroundColor: Colors.white,
          disabledForegroundColor: Colors.white,
          textStyle: AppText.button,
        ).copyWith(
          backgroundColor: WidgetStateProperty.resolveWith((states) {
            if (disabled(states)) return AppColors.navy.withValues(alpha: 0.4);
            if (states.contains(WidgetState.pressed)) return AppColors.navyPressed;
            return AppColors.navy;
          }),
          overlayColor: const WidgetStatePropertyAll(Colors.transparent),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size.fromHeight(48),
          shape: controlShape,
          backgroundColor: AppColors.navy,
          foregroundColor: Colors.white,
          textStyle: AppText.button,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size.fromHeight(48),
          shape: controlShape,
          foregroundColor: AppColors.ink,
          side: const BorderSide(color: AppColors.outline),
          textStyle: AppText.button,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          minimumSize: const Size(48, 48),
          shape: controlShape,
          foregroundColor: AppColors.navy,
          textStyle: AppText.button,
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(minimumSize: const Size(48, 48), foregroundColor: AppColors.ink),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: AppColors.navy,
        foregroundColor: Colors.white,
        elevation: 2,
        focusElevation: 2,
        hoverElevation: 3,
        highlightElevation: 3,
        shape: groupShape,
        extendedTextStyle: AppText.button,
      ),
      chipTheme: ChipThemeData(
        showCheckmark: false,
        shape: controlShape,
        color: WidgetStateProperty.resolveWith((states) => selected(states) ? AppColors.navy : AppColors.surface),
        side: WidgetStateBorderSide.resolveWith(
          (states) => BorderSide(color: selected(states) ? AppColors.navy : AppColors.outline),
        ),
        labelStyle: AppText.label.copyWith(
          color: WidgetStateColor.resolveWith((states) => selected(states) ? Colors.white : AppColors.ink),
        ),
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s8, vertical: AppSpacing.s4),
      ),
      checkboxTheme: CheckboxThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
        side: const BorderSide(color: AppColors.outline, width: 1.5),
        fillColor: WidgetStateProperty.resolveWith((states) {
          if (disabled(states)) return selected(states) ? AppColors.inkDisabled : Colors.transparent;
          return selected(states) ? AppColors.navy : Colors.transparent;
        }),
        checkColor: const WidgetStatePropertyAll(Colors.white),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) => selected(states) ? Colors.white : AppColors.outline),
        trackColor: WidgetStateProperty.resolveWith((states) => selected(states) ? AppColors.navy : AppColors.surfaceSunken),
        trackOutlineColor: WidgetStateProperty.resolveWith((states) => selected(states) ? AppColors.navy : AppColors.outline),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        indicatorColor: Colors.transparent,
        height: 64,
        elevation: 0,
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => AppText.navigation.copyWith(
            color: selected(states) ? AppColors.navy : AppColors.inkMuted,
            fontWeight: selected(states) ? FontWeight.w600 : FontWeight.w500,
          ),
        ),
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(color: selected(states) ? AppColors.navy : AppColors.inkMuted, size: 24),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppColors.ink,
        contentTextStyle: AppText.body.copyWith(color: Colors.white),
        actionTextColor: AppColors.navySoft,
        shape: controlShape,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 6,
        shape: groupShape,
        titleTextStyle: AppText.heading,
        contentTextStyle: AppText.body,
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        modalBackgroundColor: AppColors.surface,
        showDragHandle: false,
        dragHandleColor: AppColors.hairline,
        dragHandleSize: Size(32, 4),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.lg))),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        shape: controlShape,
        textStyle: AppText.body,
      ),
      datePickerTheme: const DatePickerThemeData(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        headerForegroundColor: AppColors.ink,
      ),
      timePickerTheme: const TimePickerThemeData(backgroundColor: AppColors.surface),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(color: AppColors.ink, borderRadius: BorderRadius.circular(AppRadius.sm)),
        textStyle: AppText.caption.copyWith(color: Colors.white),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: AppColors.navy,
        linearTrackColor: AppColors.surfaceSunken,
        circularTrackColor: Colors.transparent,
      ),
    );
  }
}
