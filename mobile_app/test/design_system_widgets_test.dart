import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_app/core/theme/app_theme.dart';
import 'package:mobile_app/core/widgets/assignment_row.dart';
import 'package:mobile_app/core/widgets/confirm_dialog.dart';
import 'package:mobile_app/core/widgets/fade_slide_in.dart';
import 'package:mobile_app/core/widgets/key_value.dart';
import 'package:mobile_app/core/widgets/list_group.dart';

Widget wrap(Widget child, {bool reduceMotion = false}) => MaterialApp(
  theme: AppTheme.light,
  home: MediaQuery(
    data: MediaQueryData(disableAnimations: reduceMotion),
    child: Scaffold(body: SingleChildScrollView(child: child)),
  ),
);

void main() {
  testWidgets('ListGroup memisahkan baris dengan garis dan ListRow memanggil onTap', (tester) async {
    var tapped = 0;
    await tester.pumpWidget(wrap(ListGroup(children: [
      ListRow(title: const Text('Ganti Password'), subtitle: const Text('Perbarui password'), onTap: () => tapped++),
      const ListRow(title: Text('Biometric')),
    ])));
    expect(find.byType(Divider), findsOneWidget);
    // Baris yang bisa ditekan mendapat chevron; baris statis tidak.
    expect(find.byIcon(Icons.chevron_right_rounded), findsOneWidget);
    await tester.tap(find.text('Ganti Password'));
    expect(tapped, 1);
    expect(tester.getSize(find.byType(ListRow).first).height, greaterThanOrEqualTo(56));
  });

  testWidgets('KeyValue memakai font mono untuk data', (tester) async {
    await tester.pumpWidget(wrap(const KeyValueRow(children: [
      KeyValue(label: 'NIM', value: '2301001', isData: true),
      KeyValue(label: 'Prodi', value: 'TRPL'),
    ])));
    expect(tester.widget<Text>(find.text('2301001')).style?.fontFamily, AppFonts.mono);
    expect(tester.widget<Text>(find.text('TRPL')).style?.fontFamily, AppFonts.ui);
  });

  test('AssignmentRow.isUrgent: < 24 jam dan belum dikumpulkan', () {
    final now = DateTime(2026, 12, 2, 10);
    expect(AssignmentRow.isUrgent(DateTime(2026, 12, 3, 9), 'Belum dikumpulkan', now: now), isTrue);
    expect(AssignmentRow.isUrgent(DateTime(2026, 12, 3, 9), 'Sudah dikumpulkan', now: now), isFalse);
    expect(AssignmentRow.isUrgent(DateTime(2026, 12, 4, 9), 'Belum dikumpulkan', now: now), isFalse);
    expect(AssignmentRow.isUrgent(DateTime(2026, 12, 2, 9), 'Lewat deadline', now: now), isFalse);
    expect(AssignmentRow.isUrgent(null, null, now: now), isFalse);
  });

  testWidgets('AssignmentRow menampilkan kolom tanggal dan label deadline untuk pembaca layar', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(wrap(ListGroup(children: [
      AssignmentRow(
        title: 'Layout',
        courseLabel: 'IF301 · Mobile',
        deadline: DateTime(2026, 12, 8, 16, 59),
        deadlineLabel: 'Deadline: 8/12/2026 16:59',
        urgent: true,
        onTap: () {},
      ),
    ])));
    expect(find.text('8'), findsOneWidget);
    expect(find.text('DES'), findsOneWidget);
    expect(find.text('16:59'), findsOneWidget);
    expect(tester.widget<Text>(find.text('8')).style?.color, AppColors.amber);
    // Baris yang bisa ditekan digabung menjadi satu node: deadline lengkap dibaca bersama judul tugas.
    expect(find.bySemanticsLabel(RegExp(r'Deadline: 8/12/2026 16:59[\s\S]*Layout')), findsOneWidget);
    handle.dispose();
  });

  testWidgets('ConfirmDialog mengembalikan true/false sesuai pilihan', (tester) async {
    bool? result;
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Builder(builder: (context) => TextButton(
        onPressed: () async => result = await ConfirmDialog.show(context, title: 'Hapus', content: 'Yakin?', actionLabel: 'Hapus', destructive: true),
        child: const Text('buka'),
      )),
    ));
    await tester.tap(find.text('buka'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Batal'));
    await tester.pumpAndSettle();
    expect(result, isFalse);
    await tester.tap(find.text('buka'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Hapus'));
    await tester.pumpAndSettle();
    expect(result, isTrue);
  });

  testWidgets('FadeSlideIn langsung tampil saat gerak dikurangi', (tester) async {
    await tester.pumpWidget(wrap(const FadeSlideIn(child: Text('Isi')), reduceMotion: true));
    expect(find.byType(TweenAnimationBuilder<double>), findsNothing);
    expect(find.text('Isi'), findsOneWidget);
  });
}
