import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'support/no_home.dart';
import 'package:mobile_app/core/theme/app_theme.dart';
import 'package:mobile_app/features/admin/admin_home_screen.dart';
import 'package:mobile_app/features/admin/admin_manage_screen.dart';
import 'package:mobile_app/features/main_shell_screen.dart';
import 'package:mobile_app/providers/auth_provider.dart';
import 'package:mobile_app/routes/app_router.dart';
import 'package:mobile_app/services/admin_service.dart';
import 'package:mobile_app/services/student_service.dart';
import 'package:provider/provider.dart';

const summary = {'students': 124, 'lecturers': 18, 'studyPrograms': 4, 'courses': 36, 'pendingResetRequests': 2};

class FakeAdminService extends AdminService {
  @override
  Future<Map<String, dynamic>> getSummary() async => Map<String, dynamic>.from(summary);
}

class FakeProfileService extends StudentService {
  @override
  Future<Map<String, dynamic>> getProfile() async => {...admin, 'biometricEnabled': false, 'faceEnrolled': false};
}

const admin = {'id': 'a1', 'identifier': 'admin01', 'role': 'admin', 'name': 'Admin Akademik'};

Widget app(Widget home) => ChangeNotifierProvider<AuthProvider>(
  create: (_) => AuthProvider()..user = Map<String, dynamic>.from(admin),
  child: MaterialApp(theme: AppTheme.light, home: home),
);

void main() {
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  test('roleRedirect memisahkan rute admin dari rute role lain', () {
    expect(roleRedirect('/admin/students', 'student'), '/home');
    expect(roleRedirect('/admin/students', 'lecturer'), '/home');
    expect(roleRedirect('/courses/c1', 'admin'), '/home');
    expect(roleRedirect('/classes/k1', 'admin'), '/home');
    expect(roleRedirect('/admin/classes/k1', 'admin'), isNull);
    expect(roleRedirect('/lecturer/courses/c1', 'admin'), '/home');
    expect(roleRedirect('/assignments/a1', 'admin'), '/home');
    expect(roleRedirect('/admin/students', 'admin'), isNull);
    expect(roleRedirect('/courses/c1', 'student'), isNull);
  });

  testWidgets('Shell admin menampilkan tab Home, Kelola, Profil', (tester) async {
    await tester.pumpWidget(app(MainShellScreen(adminService: FakeAdminService(), profileService: FakeProfileService())));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Home'), findsWidgets);
    expect(find.text('Kelola'), findsOneWidget);
    expect(find.text('Profil'), findsWidgets);
    expect(find.text('Courses'), findsNothing);
  });

  testWidgets('Home admin: ringkasan, aksi cepat, permintaan reset', (tester) async {
    await tester.pumpWidget(app(AdminHomeScreen(service: FakeAdminService(), profileService: FakeProfileService(), homeService: NoHome())));
    await tester.pump(const Duration(seconds: 1));
    // Beranda v3.1: sapaan memakai nama depan saja.
    expect(find.textContaining(', Admin!'), findsOneWidget);
    expect(find.text('124'), findsOneWidget);
    expect(find.text('Mahasiswa'), findsOneWidget);
    expect(find.text('Tambah mahasiswa'), findsOneWidget);
    expect(find.text('Tambah dosen'), findsOneWidget);
    expect(find.text('Permintaan reset password'), findsOneWidget);
    expect(find.text('2 menunggu'), findsOneWidget);
  });

  testWidgets('Kelola: empat kotak menu dengan jumlah', (tester) async {
    await tester.pumpWidget(app(AdminManageScreen(service: FakeAdminService())));
    await tester.pump(const Duration(seconds: 1));
    for (final label in ['Mahasiswa', 'Dosen', 'Prodi', 'Mata Kuliah']) {
      expect(find.text(label), findsOneWidget);
    }
    expect(find.text('124 aktif'), findsOneWidget);
    expect(find.text('18 aktif'), findsOneWidget);
    expect(find.text('36 MK'), findsOneWidget);
  });
}
