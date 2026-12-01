import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_app/core/theme/app_theme.dart';
import 'package:mobile_app/features/lecturer/lecturer_home_screen.dart';
import 'package:mobile_app/features/lecturer/lecturer_profile_screen.dart';
import 'package:mobile_app/features/lecturer/submission_list_screen.dart';
import 'package:mobile_app/providers/auth_provider.dart';
import 'package:mobile_app/services/biometric_service.dart';
import 'package:mobile_app/services/lecturer_service.dart';
import 'package:mobile_app/services/student_service.dart';
import 'package:provider/provider.dart';

class FakeLecturerService extends LecturerService {
  @override
  Future<List<dynamic>> getHomeAssignments() async => [];
  @override
  Future<List<dynamic>> getCourses() async => [{'id': 'c1'}, {'id': 'c2'}, {'id': 'c3'}];
  @override
  Future<Map<String, dynamic>> getSubmissions(String assignmentId) async => {
    'assignment': {'id': assignmentId, 'courseId': 'c1', 'title': 'Tugas 1', 'courseCode': 'IF301', 'courseName': 'Mobile', 'deadline': '2026-12-08T09:59:00.000Z'},
    'submissions': [],
  };
}

class FakeProfileService extends StudentService {
  @override
  Future<Map<String, dynamic>> getProfile() async => {...lecturer, 'biometricEnabled': false, 'faceEnrolled': false};
  @override
  Future<List<dynamic>> getPasswordHistories() async => [];
}

class NoFaceBiometric extends BiometricService {
  @override
  Future<bool> supportsFace() async => false;
}

const lecturer = {'id': 'l1', 'identifier': '19800202', 'role': 'lecturer', 'name': 'Dosen Penguji', 'nip': '19800202'};

Widget app(Widget home) => ChangeNotifierProvider<AuthProvider>(
  create: (_) => AuthProvider()..user = Map<String, dynamic>.from(lecturer),
  child: MaterialApp(theme: AppTheme.light, home: home),
);

void main() {
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  testWidgets('Dashboard dosen: sapaan, NIP, jumlah MK diampu, dan tugas yang dibuat', (tester) async {
    await tester.pumpWidget(app(LecturerHomeScreen(service: FakeLecturerService(), profileService: FakeProfileService())));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Dosen Penguji'), findsOneWidget);
    expect(find.text('19800202'), findsOneWidget);
    expect(find.text('Mata kuliah diampu'), findsOneWidget);
    expect(find.text('3'), findsOneWidget);
    expect(find.text('Tugas yang Anda buat'), findsOneWidget);
    expect(find.text('Belum ada tugas yang dibuat.'), findsOneWidget);
  });

  testWidgets('Pengumpulan kosong menampilkan empty state', (tester) async {
    await tester.pumpWidget(app(LecturerSubmissionListScreen(assignmentId: 'a1', service: FakeLecturerService())));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Tugas 1'), findsOneWidget);
    expect(find.text('Belum ada mahasiswa yang mengumpulkan.'), findsOneWidget);
  });

  testWidgets('Profil dosen menampilkan NIP tanpa IPK/prodi', (tester) async {
    await tester.pumpWidget(app(LecturerProfileScreen(service: FakeProfileService(), biometric: NoFaceBiometric())));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('NIP'), findsOneWidget);
    expect(find.text('IPK'), findsNothing);
    expect(find.text('Program studi'), findsNothing);
    expect(find.text('Ganti foto'), findsOneWidget);
    await tester.pump(const Duration(seconds: 11));
  });
}
