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
  test('token Academic Blue sesuai design.md', () {
    expect(AppColors.primary, const Color(0xFF2563EB));
    expect(AppColors.primaryDark, const Color(0xFF1E40AF));
    expect(AppColors.primaryLight, const Color(0xFFDBEAFE));
    expect(AppColors.success, const Color(0xFF16A34A));
    expect(AppColors.warning, const Color(0xFFF59E0B));
    expect(AppSpacing.lg, 16);
    expect(AppRadius.card, 16);
    expect(AppText.pageHeading.fontSize, 24);
    expect(AppText.pageHeading.fontFamily, 'Manrope');
    expect(AppText.body.fontFamily, 'IBMPlexSans');
    expect(AppText.bodyMedium.fontWeight, FontWeight.w500);
    // Alias lama tetap ada agar layar yang belum dirombak tidak rusak.
    expect(AppTheme.accent, AppColors.primary);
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
    expect(colorOf(dots[0]), AppColors.primary);
    expect(colorOf(dots[2]), AppColors.primary);
    expect(colorOf(dots[3]), AppColors.border);
    expect(find.bySemanticsLabel('Langkah 3 dari 5'), findsOneWidget);
  });
}
