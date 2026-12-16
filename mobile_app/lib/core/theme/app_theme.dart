import 'package:flutter/material.dart';

/// Palet Design System v3 "Soft UI Evolution" (docs/DESIGN_SYSTEM.md): navy institusional + emas.
/// Kontras dihitung di test/theme_tokens_test.dart (teks ≥ 4.5:1, kontrol ≥ 3:1).
/// Nama v2 (`navy`, `amber`, `ink`, …) dipertahankan sebagai alias.
class AppColors {
  AppColors._();

  // Netral.
  static const background = Color(0xFFF8FAFC);
  static const surface = Color(0xFFFFFFFF);
  static const muted = Color(0xFFE9EEF5);
  static const foreground = Color(0xFF0F172A);
  static const mutedForeground = Color(0xFF475569);
  // Hanya untuk elemen nonaktif (dikecualikan dari aturan kontras).
  static const inkDisabled = Color(0xFF94A3B8);
  // Garis pemisah dekoratif; tepi kontrol wajib memakai `outline`.
  static const border = Color(0xFFCBD5E1);
  static const outline = Color(0xFF64748B);

  // Merek dan fungsi, masing-masing dengan latar tonal (`*Soft`) untuk ikon/baris.
  static const primary = Color(0xFF1E3A5F);
  static const primaryPressed = Color(0xFF152B47);
  static const primarySoft = Color(0xFFE0E7F1);
  static const secondary = Color(0xFF2563EB);
  static const secondarySoft = Color(0xFFEFF6FF);
  static const gold = Color(0xFFA16207);
  static const goldSoft = Color(0xFFFFFBEB);
  static const success = Color(0xFF15803D);
  static const successSoft = Color(0xFFF0FDF4);
  static const danger = Color(0xFFB91C1C);
  static const dangerSoft = Color(0xFFFEF2F2);

  // Alias v2.
  static const paper = background;
  static const surfaceSunken = muted;
  static const ink = foreground;
  static const inkMuted = mutedForeground;
  static const hairline = border;
  static const navy = primary;
  static const navyPressed = primaryPressed;
  static const navySoft = primarySoft;
  static const amber = gold;
  static const amberSoft = goldSoft;
}

/// Rasio kontras WCAG 2.x antara dua warna (1–21).
double contrastRatio(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final hi = la > lb ? la : lb;
  final lo = la > lb ? lb : la;
  return (hi + 0.05) / (lo + 0.05);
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

/// Radius Soft UI: chip 8, kontrol 12, kartu 16, header/sheet 24.
class AppRadius {
  AppRadius._();
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 24;
}

/// Keluarga font yang di-bundle di assets/fonts: Satoshi (judul, ITF FFL), Instrument Sans (isi, OFL), Atkinson Mono (data, OFL).
class AppFonts {
  AppFonts._();
  static const display = 'Satoshi';
  static const ui = 'InstrumentSans';
  static const mono = 'AtkinsonMono';
}

/// Skala tipografi basis 16 (DESIGN_SYSTEM.md §4).
class AppText {
  AppText._();

  static const display = TextStyle(fontFamily: AppFonts.display, fontSize: 28, height: 34 / 28, fontWeight: FontWeight.w700, color: AppColors.ink);
  static const title = TextStyle(fontFamily: AppFonts.display, fontSize: 22, height: 28 / 22, fontWeight: FontWeight.w700, color: AppColors.ink);

  static const heading = TextStyle(fontFamily: AppFonts.display, fontSize: 18, height: 24 / 18, fontWeight: FontWeight.w700, color: AppColors.ink);
  static const bodyStrong = TextStyle(fontFamily: AppFonts.ui, fontSize: 16, height: 24 / 16, fontWeight: FontWeight.w600, color: AppColors.ink);
  static const body = TextStyle(fontFamily: AppFonts.ui, fontSize: 16, height: 24 / 16, fontWeight: FontWeight.w400, color: AppColors.ink);
  static const label = TextStyle(fontFamily: AppFonts.ui, fontSize: 14, height: 20 / 14, fontWeight: FontWeight.w500, color: AppColors.ink);
  static const caption = TextStyle(fontFamily: AppFonts.ui, fontSize: 13, height: 18 / 13, fontWeight: FontWeight.w400, color: AppColors.inkMuted);
  static const overline = TextStyle(fontFamily: AppFonts.ui, fontSize: 12, height: 16 / 12, fontWeight: FontWeight.w600, letterSpacing: 0.6, color: AppColors.inkMuted);

  // Data akademik (NIM, NIP, kode MK, IPK, jam): angka tabular.
  static const data = TextStyle(fontFamily: AppFonts.mono, fontSize: 15, height: 22 / 15, fontWeight: FontWeight.w500, color: AppColors.ink, fontFeatures: [FontFeature.tabularFigures()]);
  // Data kecil sekunder: kode MK, SKS, ukuran file, waktu di baris meta.
  static const dataCaption = TextStyle(fontFamily: AppFonts.mono, fontSize: 13, height: 18 / 13, fontWeight: FontWeight.w400, color: AppColors.inkMuted, fontFeatures: [FontFeature.tabularFigures()]);
  // Angka besar di ubin ringkasan beranda (mono hanya punya 400/500).
  static const statValue = TextStyle(fontFamily: AppFonts.mono, fontSize: 22, height: 28 / 22, fontWeight: FontWeight.w500, color: AppColors.ink, fontFeatures: [FontFeature.tabularFigures()]);
  static const dataLarge = TextStyle(fontFamily: AppFonts.mono, fontSize: 28, height: 32 / 28, fontWeight: FontWeight.w500, color: AppColors.ink, fontFeatures: [FontFeature.tabularFigures()]);

  static const button = TextStyle(fontFamily: AppFonts.ui, fontSize: 14, height: 20 / 14, fontWeight: FontWeight.w600);

  // Varian teks isi untuk nilai dan judul menu.
  static const bodyMedium = TextStyle(fontFamily: AppFonts.ui, fontSize: 16, height: 24 / 16, fontWeight: FontWeight.w500, color: AppColors.ink);
  static const support = caption;
  // Label tab navigasi bawah.
  static const navigation = TextStyle(fontFamily: AppFonts.ui, fontSize: 13, height: 18 / 13, fontWeight: FontWeight.w500);
}

/// Bayangan lembut berlapis (Soft UI): `card` untuk kartu/grup, `raised` untuk sheet dan header.
class AppShadows {
  AppShadows._();
  static const card = [
    BoxShadow(color: Color(0x0A0F172A), blurRadius: 2, offset: Offset(0, 1)),
    BoxShadow(color: Color(0x0F0F172A), blurRadius: 12, offset: Offset(0, 4)),
  ];
  static const raised = [
    BoxShadow(color: Color(0x0F0F172A), blurRadius: 4, offset: Offset(0, 2)),
    BoxShadow(color: Color(0x140F172A), blurRadius: 24, offset: Offset(0, 8)),
  ];
}

/// Lapisan melayang (bottom sheet, dialog): sama dengan `AppShadows.raised`.
const List<BoxShadow> floatingShadow = AppShadows.raised;

/// Ukuran ikon bersama.
class AppIconSize {
  AppIconSize._();
  static const double sm = 20;
  static const double md = 24;
}

/// Durasi gerak bersama (DESIGN_SYSTEM.md §8).
class AppMotion {
  AppMotion._();
  // Umpan balik tekan.
  static const fast = Duration(milliseconds: 150);
  static const base = Duration(milliseconds: 200);
  static const slow = Duration(milliseconds: 300);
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
    secondary: AppColors.secondary,
    onSecondary: Colors.white,
    secondaryContainer: AppColors.secondarySoft,
    onSecondaryContainer: AppColors.secondary,
    tertiary: AppColors.gold,
    onTertiary: Colors.white,
    tertiaryContainer: AppColors.goldSoft,
    onTertiaryContainer: AppColors.gold,
    error: AppColors.danger,
    onError: Colors.white,
    errorContainer: AppColors.dangerSoft,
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
    scrim: Color(0x990F172A),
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
        titleTextStyle: AppText.heading,
        iconTheme: IconThemeData(color: AppColors.ink, size: 24),
      ),
      cardTheme: const CardThemeData(
        color: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(AppRadius.lg))),
      ),
      listTileTheme: const ListTileThemeData(
        iconColor: AppColors.inkMuted,
        textColor: AppColors.ink,
        contentPadding: EdgeInsets.symmetric(horizontal: AppSpacing.s16),
        minVerticalPadding: 14,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.muted,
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
        disabledBorder: inputBorder.copyWith(borderSide: const BorderSide(color: AppColors.border)),
        focusedBorder: inputBorder.copyWith(borderSide: const BorderSide(color: AppColors.navy, width: 2)),
        errorBorder: inputBorder.copyWith(borderSide: const BorderSide(color: AppColors.danger)),
        focusedErrorBorder: inputBorder.copyWith(borderSide: const BorderSide(color: AppColors.danger, width: 2)),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          minimumSize: const Size.fromHeight(52),
          shape: controlShape,
          elevation: 0,
          foregroundColor: Colors.white,
          disabledForegroundColor: Colors.white,
          textStyle: AppText.button,
        ).copyWith(
          backgroundColor: WidgetStateProperty.resolveWith((states) {
            if (disabled(states)) return AppColors.navy.withValues(alpha: 0.38);
            if (states.contains(WidgetState.pressed)) return AppColors.navyPressed;
            return AppColors.navy;
          }),
          overlayColor: const WidgetStatePropertyAll(Colors.transparent),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size.fromHeight(52),
          shape: controlShape,
          backgroundColor: AppColors.navy,
          foregroundColor: Colors.white,
          textStyle: AppText.button,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size.fromHeight(52),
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
          foregroundColor: AppColors.secondary,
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
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.sm)),
        color: WidgetStateProperty.resolveWith((states) => selected(states) ? AppColors.primarySoft : AppColors.surface),
        side: WidgetStateBorderSide.resolveWith(
          (states) => BorderSide(color: selected(states) ? AppColors.navy : AppColors.outline),
        ),
        labelStyle: AppText.label.copyWith(
          color: WidgetStateColor.resolveWith((states) => selected(states) ? AppColors.primary : AppColors.ink),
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
        indicatorColor: AppColors.primarySoft,
        indicatorShape: const StadiumBorder(),
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        height: 68,
        elevation: 0,
        shadowColor: AppColors.foreground,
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
        insetPadding: const EdgeInsets.fromLTRB(AppSpacing.s16, 0, AppSpacing.s16, AppSpacing.s16),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 3,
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
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.xl))),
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
