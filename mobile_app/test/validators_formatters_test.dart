import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_app/core/formatters.dart';
import 'package:mobile_app/core/validators.dart';
import 'package:mobile_app/features/auth/change_password_screen.dart';
import 'package:mobile_app/providers/auth_provider.dart';
import 'package:provider/provider.dart';

void main() {
  group('Validator', () {
    test('IPK menerima koma, rentang 0–4', () {
      expect(parseGpa('3,5'), 3.5);
      expect(parseGpa(' 4 '), 4.0);
      expect(parseGpa('abc'), isNull);
      expect(validateGpa('4,5'), 'IPK harus angka 0.00–4.00.');
      expect(validateGpa('3,50'), isNull);
      expect(validateGpa(''), 'IPK harus angka 0.00–4.00.');
      expect(validateGpa('NaN'), 'IPK harus angka 0.00–4.00.');
      expect(validateGpa('Infinity'), 'IPK harus angka 0.00–4.00.');
    });

    test('teks wajib diisi', () {
      expect(validateRequiredText(' ', 'Nama'), 'Nama wajib diisi.');
      expect(validateRequiredText('Budi', 'Nama'), isNull);
    });

    test('login dan NIM/NIP wajib diisi', () {
      expect(validateLogin('', 'x'), loginRequiredMessage);
      expect(validateLogin('  ', 'x'), loginRequiredMessage);
      expect(validateLogin('2301001', ''), loginRequiredMessage);
      expect(validateLogin('2301001', 'Rahasia1'), isNull);
      expect(validateIdentifier(' '), identifierRequiredMessage);
      expect(validateIdentifier('2301001'), isNull);
    });

    test('aturan password selaras dengan backend', () {
      PasswordRules check(String value) => PasswordRules.check(
        value,
        currentPassword: 'Lama12345',
        identifier: '2301001a',
      );
      expect(check('Baru123').minLength, isFalse);
      expect(check('abcdefgh').hasLetterAndNumber, isFalse);
      expect(check('12345678').hasLetterAndNumber, isFalse);
      expect(check('a1${'x' * 71}').maxLength, isFalse);
      expect(check('Lama12345').differsFromCurrent, isFalse);
      expect(check('2301001a').differsFromIdentifier, isFalse);
      expect(check('Baru12345').allMet, isTrue);
      expect(check('').allMet, isFalse);
    });

    test('form tugas: judul dan deadline wajib', () {
      expect(validateAssignmentForm(' ', DateTime(2026)), 'Judul wajib diisi.');
      expect(validateAssignmentForm('Tugas', null), 'Deadline wajib dipilih.');
      expect(validateAssignmentForm('Tugas', DateTime(2026)), isNull);
    });
  });

  group('Formatter dan parsing', () {
    test('deadline ISO UTC diparse ke waktu lokal, tidak valid jadi "-"', () {
      final parsed = parseDeadline('2026-12-08T09:59:00.000Z');
      expect(parsed, isNotNull);
      expect(parsed!.isUtc, isFalse);
      expect(parsed.toUtc(), DateTime.utc(2026, 12, 8, 9, 59));
      expect(parseDeadline(null), isNull);
      expect(parseDeadline('bukan tanggal'), isNull);
      expect(formatDate(null), '-');
      expect(formatDateTime(DateTime(2026, 12, 8, 16, 5)), '8/12/2026 16:05');
    });

    test('IPK dua desimal', () {
      expect(formatGpa('3.5'), '3.50');
      expect(formatGpa(3.25), '3.25');
      expect(formatGpa(null), '0.00');
      expect(formatGpa('abc'), '0.00');
    });

    test('nama hari dan jam tanpa detik', () {
      expect(dayName(1), 'Senin');
      expect(dayName('7'), 'Minggu');
      expect(dayName(9), '9');
      expect(formatTime('08:00:00'), '08:00');
      expect(formatTime('8:05'), '08:05');
    });

    test('jadwal dari API dosen (camelCase) dan mahasiswa (snake_case)', () {
      expect(
        formatSchedule({
          'dayOfWeek': 1,
          'startTime': '08:00:00',
          'endTime': '09:40:00',
          'room': 'A101',
        }),
        'Senin · 08:00–09:40 · A101',
      );
      expect(
        formatSchedule({
          'day_of_week': 4,
          'start_time': '13:00:00',
          'end_time': '14:40:00',
          'room': null,
        }),
        'Kamis · 13:00–14:40 · -',
      );
    });

    test('nama file unduhan: filename* UTF-8 diutamakan', () {
      expect(
        filenameFromContentDisposition(
          "attachment; filename=\"Laporan_final.pdf\"; filename*=UTF-8''Laporan%E2%80%94final.pdf",
        ),
        'Laporan—final.pdf',
      );
      expect(
        filenameFromContentDisposition('attachment; filename="laporan.pdf"'),
        'laporan.pdf',
      );
      expect(filenameFromContentDisposition(null), 'pengumpulan.bin');
    });

    test('nama file dibersihkan dari path traversal', () {
      expect(safeFilename('../../shared_prefs/x.pdf'), 'x.pdf');
      expect(safeFilename(r'..\..\x.pdf'), 'x.pdf');
      expect(safeFilename('..'), 'pengumpulan.bin');
      expect(
        filenameFromContentDisposition(
          "attachment; filename*=UTF-8''..%2F..%2Fa.pdf",
        ),
        'a.pdf',
      );
    });
  });

  testWidgets('Ganti password menampilkan aturan "Tidak boleh sama dengan NIM/NIP"', (
    tester,
  ) async {
    final auth = AuthProvider()..user = {'identifier': '2301001a'};
    await tester.pumpWidget(
      ChangeNotifierProvider<AuthProvider>.value(
        value: auth,
        child: const MaterialApp(home: ChangePasswordScreen()),
      ),
    );
    expect(find.text('Tidak boleh sama dengan NIM/NIP'), findsOneWidget);

    // Password baru = NIM: aturan tidak terpenuhi dan simpan ditolak di aplikasi.
    await tester.enterText(find.byType(TextField).at(0), 'Lama12345');
    await tester.enterText(find.byType(TextField).at(1), '2301001a');
    await tester.enterText(find.byType(TextField).at(2), '2301001a');
    await tester.pump();
    final ruleText = tester.widget<Text>(
      find.text('Tidak boleh sama dengan NIM/NIP'),
    );
    expect(ruleText.style?.color, isNot(const Color(0xFF15803D)));
    await tester.ensureVisible(find.text('Simpan Password'));
    await tester.pump();
    await tester.tap(find.text('Simpan Password'));
    await tester.pump();
    expect(
      find.text('Password baru belum memenuhi semua aturan.'),
      findsOneWidget,
    );
  });
}
