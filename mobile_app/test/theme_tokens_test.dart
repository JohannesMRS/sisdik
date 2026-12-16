import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_app/core/theme/app_theme.dart';

/// Desain v3: kontras token (WCAG 2.x) dan alias nama lama.
void main() {
  test('kontras teks utama dan pendukung', () {
    expect(contrastRatio(AppColors.foreground, AppColors.background), greaterThan(17));
    expect(contrastRatio(AppColors.mutedForeground, AppColors.muted), greaterThanOrEqualTo(4.5));
    expect(contrastRatio(AppColors.mutedForeground, AppColors.surface), greaterThanOrEqualTo(4.5));
    expect(contrastRatio(Colors.white, AppColors.primary), greaterThanOrEqualTo(4.5));
    expect(contrastRatio(AppColors.outline, AppColors.surface), greaterThanOrEqualTo(3));
  });

  test('warna fungsi di atas surface dan latar tonalnya ≥ 4.5', () {
    final pairs = {
      'gold': (AppColors.gold, AppColors.goldSoft),
      'secondary': (AppColors.secondary, AppColors.secondarySoft),
      'success': (AppColors.success, AppColors.successSoft),
      'danger': (AppColors.danger, AppColors.dangerSoft),
      'primary': (AppColors.primary, AppColors.primarySoft),
    };
    for (final entry in pairs.entries) {
      final (fg, soft) = entry.value;
      expect(contrastRatio(fg, AppColors.surface), greaterThanOrEqualTo(4.5), reason: '${entry.key} di surface');
      expect(contrastRatio(fg, soft), greaterThanOrEqualTo(4.5), reason: '${entry.key} di latar tonal');
    }
  });

  test('alias nama lama menunjuk token baru', () {
    expect(AppColors.navy, AppColors.primary);
    expect(AppColors.amber, AppColors.gold);
    expect(AppColors.paper, AppColors.background);
    expect(AppColors.ink, AppColors.foreground);
    expect(AppColors.inkMuted, AppColors.mutedForeground);
    expect(AppColors.hairline, AppColors.border);
    expect(AppColors.surfaceSunken, AppColors.muted);
    expect(AppColors.background, const Color(0xFFF8FAFC));
    expect(AppColors.primary, const Color(0xFF1E3A5F));
  });

  test('font, radius, gerak, dan tema', () {
    expect(AppFonts.ui, 'InstrumentSans');
    expect(AppFonts.display, 'Satoshi');
    expect(AppText.title.fontFamily, 'Satoshi');
    expect(AppText.heading.fontFamily, 'Satoshi');
    expect(AppText.body.fontFamily, 'InstrumentSans');
    expect(AppText.button.fontFamily, 'InstrumentSans');
    expect(AppFonts.mono, 'AtkinsonMono');
    expect([AppRadius.sm, AppRadius.md, AppRadius.lg, AppRadius.xl], [8, 12, 16, 24]);
    expect(AppMotion.fast, const Duration(milliseconds: 150));
    expect(AppMotion.slow, const Duration(milliseconds: 300));
    expect(AppShadows.card, hasLength(2));
    expect(AppText.statValue.fontFamily, AppFonts.mono);
    final theme = AppTheme.light;
    expect(theme.scaffoldBackgroundColor, AppColors.background);
    expect(theme.colorScheme.secondary, AppColors.secondary);
  });
}
