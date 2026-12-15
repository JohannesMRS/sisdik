import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_app/core/formatters.dart';
import 'package:mobile_app/core/theme/app_theme.dart';
import 'package:mobile_app/core/validators.dart';
import 'package:mobile_app/features/profile/profile_about_section.dart';
import 'package:mobile_app/features/profile/user_profile_screen.dart';
import 'package:mobile_app/services/profile_service.dart';

class FakeProfileService extends ProfileService {
  final updates = <Map<String, dynamic>>[];
  Map<String, dynamic> other = {};
  @override
  Future<Map<String, dynamic>> updateMyProfile(Map<String, dynamic> body) async {
    updates.add(body);
    return {'bio': body['bio'], 'email': body['email'], 'phone': '6281234567890'};
  }
  @override
  Future<Map<String, dynamic>> getUserProfile(String id) async => other;
}

Widget app(Widget home) => MaterialApp(theme: AppTheme.light, home: home);

void setView(WidgetTester tester) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(800, 1600);
  addTearDown(tester.view.reset);
}

void main() {
  group('formatter & validator', () {
    test('formatPhone', () {
      expect(formatPhone('6281234567890'), '+62 812-3456-7890');
      expect(formatPhone('628123456789'), '+62 812-3456-789');
      expect(formatPhone(null), '-');
    });
    test('displayNameWithTitle', () {
      expect(displayNameWithTitle('Dr.', 'Budi', 'S.Kom., M.Kom.'), 'Dr. Budi, S.Kom., M.Kom.');
      expect(displayNameWithTitle(null, 'Budi', ''), 'Budi');
      expect(displayNameWithTitle('', 'Budi', 'S.T.'), 'Budi, S.T.');
    });
    test('genderLabel', () {
      expect(genderLabel('L'), 'Laki-laki');
      expect(genderLabel('P'), 'Perempuan');
      expect(genderLabel(null), '-');
    });
    test('validateEmail & validatePhone (kosong boleh)', () {
      expect(validateEmail(''), isNull);
      expect(validateEmail('budi@mail.com'), isNull);
      expect(validateEmail('budi@'), 'Format email tidak valid.');
      expect(validatePhone(''), isNull);
      expect(validatePhone('0812-3456-7890'), isNull);
      expect(validatePhone('+62 812 3456 789'), isNull);
      expect(validatePhone('12345'), 'Nomor WA tidak valid.');
    });
  });

  testWidgets('Tentang & kontak: tampil, lalu ubah lewat sheet', (tester) async {
    setView(tester);
    final service = FakeProfileService();
    Map<String, dynamic>? updated;
    final profile = {
      'role': 'lecturer', 'gender': 'L', 'bio': 'Dosen jaringan', 'email': 'dosen@polmed.ac.id', 'phone': '6282222222222',
      'academicTitlePrefix': 'Dr.', 'academicTitleSuffix': 'M.Kom.',
    };
    await tester.pumpWidget(app(Scaffold(body: ListView(children: [
      ProfileAboutSection(profile: profile, service: service, onUpdated: (value) => updated = value),
    ]))));
    expect(find.text('Tentang & kontak'), findsOneWidget);
    expect(find.text('Dr. · M.Kom.'), findsOneWidget);
    expect(find.text('Laki-laki'), findsOneWidget);
    expect(find.text('Dosen jaringan'), findsOneWidget);
    expect(find.text('dosen@polmed.ac.id'), findsOneWidget);
    expect(find.text('+62 822-2222-2222'), findsOneWidget);
    expect(find.text('Gelar dan jenis kelamin diubah oleh admin.'), findsOneWidget);

    await tester.tap(find.text('Ubah'));
    await tester.pumpAndSettle();
    expect(find.text('Ubah profil'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('profile-email')), 'salah@');
    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();
    expect(find.text('Format email tidak valid.'), findsOneWidget);
    expect(service.updates, isEmpty);

    await tester.enterText(find.byKey(const Key('profile-email')), 'baru@polmed.ac.id');
    await tester.enterText(find.byKey(const Key('profile-phone')), '0812-3456-7890');
    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();
    expect(service.updates.single, {'bio': 'Dosen jaringan', 'email': 'baru@polmed.ac.id', 'phone': '0812-3456-7890'});
    expect(find.text('Ubah profil'), findsNothing);
    expect(updated?['phone'], '6281234567890');
  });

  testWidgets('Profil pengguna lain dengan kontak: tombol Kirim email & Chat WhatsApp', (tester) async {
    setView(tester);
    final service = FakeProfileService()..other = {
      'id': 'l1', 'role': 'lecturer', 'fullName': 'Budi', 'academicTitlePrefix': 'Dr.', 'academicTitleSuffix': 'S.Kom.',
      'gender': 'L', 'bio': 'Pengampu jaringan', 'identifier': '1987', 'email': 'budi@polmed.ac.id', 'phone': '6282222222222',
    };
    final launched = <Uri>[];
    await tester.pumpWidget(app(UserProfileScreen(userId: 'l1', service: service, launcher: (uri) async { launched.add(uri); return true; })));
    await tester.pumpAndSettle();
    expect(find.text('Dr. Budi, S.Kom.'), findsOneWidget);
    expect(find.text('Pengampu jaringan'), findsOneWidget);
    await tester.tap(find.text('Kirim email'));
    await tester.tap(find.text('Chat WhatsApp'));
    await tester.pump();
    expect(launched.map((u) => u.toString()), ['mailto:budi@polmed.ac.id', 'https://wa.me/6282222222222']);
  });

  testWidgets('Profil pengguna lain tanpa kontak: tombol tidak ada', (tester) async {
    setView(tester);
    final service = FakeProfileService()..other = {
      'id': 's2', 'role': 'student', 'fullName': 'Ani', 'gender': 'P', 'bio': null, 'identifier': '2201',
      'studyProgram': {'code': 'TRPL', 'name': 'D4 TRPL'},
    };
    await tester.pumpWidget(app(UserProfileScreen(userId: 's2', service: service)));
    await tester.pumpAndSettle();
    expect(find.text('Ani'), findsOneWidget);
    expect(find.text('Kirim email'), findsNothing);
    expect(find.text('Chat WhatsApp'), findsNothing);
    expect(find.text('Kontak hanya terlihat oleh dosen pengampu atau dosen wali.'), findsOneWidget);
  });
}
