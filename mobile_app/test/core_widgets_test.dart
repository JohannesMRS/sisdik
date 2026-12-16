import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_app/core/theme/app_theme.dart';
import 'package:mobile_app/core/widgets/app_bottom_nav.dart';
import 'package:mobile_app/core/widgets/empty_state.dart';
import 'package:mobile_app/core/widgets/info_tile.dart';
import 'package:mobile_app/core/widgets/section_header.dart';
import 'package:mobile_app/core/widgets/step_dots.dart';

Widget wrap(Widget child) => MaterialApp(
  theme: AppTheme.light,
  home: Scaffold(body: child),
);

void main() {
  test('token Design System v3 sesuai DESIGN_SYSTEM.md', () {
    expect(AppColors.navy, const Color(0xFF1E3A5F));
    expect(AppColors.paper, const Color(0xFFF8FAFC));
    expect(AppColors.ink, const Color(0xFF0F172A));
    expect(AppColors.amber, const Color(0xFFA16207));
    expect(AppColors.success, const Color(0xFF15803D));
    expect(AppColors.danger, const Color(0xFFB91C1C));
    expect(AppSpacing.s16, 16);
    expect(AppSpacing.gutter, 20);
    expect(AppRadius.lg, 16);
    expect(AppText.display.fontSize, 28);
    expect(AppText.display.fontFamily, 'PlusJakartaSans');
    expect(AppText.body.fontSize, 16);
    expect(AppText.body.fontFamily, 'PlusJakartaSans');
    expect(AppText.data.fontFamily, 'AtkinsonMono');
    expect(AppText.bodyMedium.fontWeight, FontWeight.w500);
    // Tema memetakan token ke ColorScheme (tanpa warna turunan fromSeed).
    final scheme = AppTheme.light.colorScheme;
    expect(scheme.primary, AppColors.navy);
    expect(scheme.secondary, AppColors.secondary);
    expect(scheme.tertiary, AppColors.amber);
    expect(scheme.error, AppColors.danger);
    expect(scheme.outline, AppColors.outline);
    expect(AppTheme.light.scaffoldBackgroundColor, AppColors.paper);
  });

  testWidgets('SectionHeader menampilkan judul dan aksi memanggil callback', (tester) async {
    var tapped = false;
    await tester.pumpWidget(wrap(SectionHeader(title: 'Tugas terbaru', actionLabel: 'Lihat', onAction: () => tapped = true)));
    expect(find.text('Tugas terbaru'), findsOneWidget);
    await tester.tap(find.text('Lihat'));
    expect(tapped, isTrue);
  });

  testWidgets('InfoTile menampilkan label dan nilai', (tester) async {
    await tester.pumpWidget(wrap(const InfoTile(label: 'NIM', value: '2301001', icon: Icons.badge_rounded)));
    expect(find.text('NIM'), findsOneWidget);
    expect(find.text('2301001'), findsOneWidget);
  });

  testWidgets('AppBottomNav tiga tab dan onTap mengirim indeks', (tester) async {
    int? selected;
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(bottomNavigationBar: AppBottomNav(currentIndex: 0, onTap: (value) => selected = value)),
    ));
    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Courses'), findsOneWidget);
    await tester.tap(find.text('Profile'));
    expect(selected, 2);
  });

  testWidgets('EmptyState lama tanpa ikon tetap bisa dibuat dan menampilkan ikon bawaan', (tester) async {
    await tester.pumpWidget(wrap(const EmptyState(title: 'Kosong', description: 'Belum ada data.')));
    expect(find.text('Kosong'), findsOneWidget);
    expect(find.byIcon(Icons.inbox_rounded), findsOneWidget);
  });

  testWidgets('StepDots menampilkan jumlah langkah dan menandai yang aktif/selesai', (tester) async {
    await tester.pumpWidget(wrap(const StepDots(total: 5, current: 2)));
    final dots = tester.widgetList<AnimatedContainer>(find.byType(AnimatedContainer)).toList();
    expect(dots, hasLength(5));
    Color colorOf(AnimatedContainer dot) => (dot.decoration! as BoxDecoration).color!;
    expect(colorOf(dots[0]), AppColors.navy);
    expect(colorOf(dots[2]), AppColors.navy);
    expect(colorOf(dots[3]), AppColors.hairline);
    expect(find.bySemanticsLabel('Langkah 3 dari 5'), findsOneWidget);
  });
}
