import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_app/core/formatters.dart';
import 'package:mobile_app/core/theme/app_theme.dart';
import 'package:mobile_app/features/student/assignment_detail_screen.dart';
import 'package:mobile_app/features/student/courses_screen.dart';
import 'package:mobile_app/features/student/home_screen.dart';
import 'package:mobile_app/features/student/profile_screen.dart';
import 'package:mobile_app/providers/auth_provider.dart';
import 'package:mobile_app/services/biometric_service.dart';
import 'package:mobile_app/services/student_service.dart';
import 'package:provider/provider.dart';

class FakeStudentService extends StudentService {
  final List<dynamic> assignments;
  final Map<String, dynamic> profile;
  FakeStudentService({this.assignments = const [], this.profile = const {}});

  @override
  Future<List<dynamic>> getHomeAssignments() async => assignments;
  @override
  Future<Map<String, dynamic>> getProfile() async => profile;
  @override
  Future<List<dynamic>> getPasswordHistories() async => [];
  @override
  Future<List<dynamic>> getClasses() async => [
    {'id': 'k1', 'course': {'code': 'TRPL301', 'name': 'Pemrograman Mobile', 'credits': 3, 'semester': 3}, 'classGroupName': 'TRPL 3A', 'period': {'label': '2026/2027 Ganjil', 'isActive': true}, 'lecturers': [{'name': 'Dosen Koord', 'isCoordinator': true}, {'name': 'Dosen Tim', 'isCoordinator': false}], 'schedules': []},
    {'id': 'k0', 'course': {'code': 'TRPL201', 'name': 'Algoritma Lama', 'credits': 2, 'semester': 2}, 'classGroupName': 'TRPL 2A', 'period': {'label': '2025/2026 Genap', 'isActive': false}, 'lecturers': [], 'schedules': []},
  ];
  Map<String, dynamic>? assignmentDetail;
  @override
  Future<Map<String, dynamic>> getAssignmentDetail(String assignmentId) async => assignmentDetail!;
  @override
  Future<List<dynamic>> getSubmissionHistory(String assignmentId) async => [];
}

class NoFaceBiometric extends BiometricService {
  @override
  Future<bool> supportsFace() async => false;
}

Widget app(Widget home, AuthProvider auth) => ChangeNotifierProvider<AuthProvider>.value(
  value: auth,
  child: MaterialApp(theme: AppTheme.light, home: home),
);

const student = {
  'id': '1',
  'identifier': '2301001',
  'role': 'student',
  'name': 'Budi Mahasiswa',
  'nim': '2301001',
  'gpa': 3.5,
  'studyProgram': 'Teknik Komputer',
};

void main() {
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  test('greeting mengikuti jam', () {
    expect(greeting(DateTime(2026, 1, 1, 4)), 'Selamat pagi');
    expect(greeting(DateTime(2026, 1, 1, 10, 59)), 'Selamat pagi');
    expect(greeting(DateTime(2026, 1, 1, 11)), 'Selamat siang');
    expect(greeting(DateTime(2026, 1, 1, 14, 59)), 'Selamat siang');
    expect(greeting(DateTime(2026, 1, 1, 15)), 'Selamat sore');
    expect(greeting(DateTime(2026, 1, 1, 17, 59)), 'Selamat sore');
    expect(greeting(DateTime(2026, 1, 1, 18)), 'Selamat malam');
    expect(greeting(DateTime(2026, 1, 1, 3, 59)), 'Selamat malam');
  });

  test('ukuran file mudah dibaca', () {
    expect(formatFileSize(512), '512 B');
    expect(formatFileSize(1536), '1.5 KB');
    expect(formatFileSize(2 * 1024 * 1024), '2.0 MB');
    expect(formatFileSize(null), '-');
  });

  testWidgets('Dashboard: sapaan, kartu info (NIM, prodi, IPK), dan empty state tugas', (tester) async {
    final auth = AuthProvider()..user = Map<String, dynamic>.from(student);
    await tester.pumpWidget(app(HomeScreen(service: FakeStudentService()), auth));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Budi Mahasiswa'), findsOneWidget);
    expect(find.text('2301001'), findsOneWidget);
    expect(find.text('Teknik Komputer'), findsOneWidget);
    expect(find.text('3.50'), findsOneWidget);
    expect(find.text('Tugas terbaru'), findsOneWidget);
    expect(find.text('Tidak ada tugas untuk saat ini.'), findsOneWidget);
  });

  testWidgets('Dashboard: prodi kosong tampil "-" dan kartu tugas menampilkan status ber-ikon', (tester) async {
    final auth = AuthProvider()..user = {...student, 'studyProgram': null};
    final service = FakeStudentService(assignments: [
      {'id': 'a', 'courseCode': 'IF301', 'courseName': 'Mobile', 'title': 'Layout', 'description': 'Buat layout', 'deadline': '2026-12-08T09:59:00.000Z', 'status': 'Sudah dikumpulkan'},
    ]);
    await tester.pumpWidget(app(HomeScreen(service: service), auth));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('-'), findsOneWidget);
    expect(find.text('Layout'), findsOneWidget);
    expect(find.byIcon(Icons.check_circle_rounded), findsOneWidget);
  });

  testWidgets('Dashboard memuat ulang profil dari server: IPK & prodi terbaru tanpa login ulang', (tester) async {
    // Data login lama: IPK 3.50, prodi kosong. Server kini: IPK 3.86, prodi Teknik Komputer.
    final auth = AuthProvider()..user = {...student, 'gpa': 3.5, 'studyProgram': null};
    final service = FakeStudentService(profile: {...student, 'gpa': 3.86, 'studyProgram': 'Teknik Komputer'});
    await tester.pumpWidget(app(HomeScreen(service: service), auth));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('3.86'), findsOneWidget);
    expect(find.text('3.50'), findsNothing);
    expect(find.text('Teknik Komputer'), findsOneWidget);
    expect(auth.user!['gpa'], 3.86);
  });

  test('applyProfile memperbarui data pengguna tanpa mengubah status login', () {
    final auth = AuthProvider()
      ..status = AuthStatus.authenticated
      ..user = {...student, 'gpa': 3.5, 'token': 'tetap'};
    var notified = 0;
    auth.addListener(() => notified++);
    auth.applyProfile({'gpa': 3.77, 'studyProgram': 'Manajemen Informatika', 'mustChangePassword': true});
    expect(auth.user!['gpa'], 3.77);
    expect(auth.user!['studyProgram'], 'Manajemen Informatika');
    expect(auth.user!['token'], 'tetap');
    expect(auth.status, AuthStatus.authenticated);
    expect(notified, 1);
  });

  testWidgets('Profil: prodi, tombol ganti foto, dan bagian keamanan', (tester) async {
    final auth = AuthProvider()..user = Map<String, dynamic>.from(student);
    await tester.pumpWidget(app(
      ProfileScreen(service: FakeStudentService(profile: {...student, 'biometricEnabled': false, 'faceEnrolled': false}), biometric: NoFaceBiometric()),
      auth,
    ));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Teknik Komputer'), findsOneWidget);
    expect(find.text('Ganti foto'), findsOneWidget);
    expect(find.text('Keamanan'), findsOneWidget);
    expect(find.text('Ganti Password'), findsOneWidget);
    // Cek status face service memakai Dio (timeout 10 detik); habiskan timernya.
    await tester.pump(const Duration(seconds: 11));
  });

  testWidgets('Mata Kuliah memisahkan kelas periode aktif dan riwayat', (tester) async {
    final auth = AuthProvider()..user = Map<String, dynamic>.from(student);
    await tester.pumpWidget(app(CoursesScreen(service: FakeStudentService()), auth));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Pemrograman Mobile'), findsOneWidget);
    expect(find.text('Riwayat'), findsOneWidget);
    expect(find.text('Algoritma Lama'), findsOneWidget);
    expect(find.textContaining('Dosen Koord (koordinator)'), findsOneWidget);
    // Kelas aktif tampil di atas riwayat.
    expect(tester.getTopLeft(find.text('Pemrograman Mobile')).dy, lessThan(tester.getTopLeft(find.text('Riwayat')).dy));
  });

  Map<String, dynamic> detail({Map<String, dynamic>? attachment}) => {
    'id': 'a1', 'classId': 'k1', 'courseCode': 'TRPL301', 'courseName': 'Pemrograman Mobile', 'title': 'Essay 1',
    'description': 'Paragraf pertama.\n\nParagraf kedua yang panjang.', 'deadline': '2026-12-20T09:00:00.000Z',
    'status': 'belum', 'attachment': attachment,
  };

  testWidgets('Detail tugas menampilkan soal utuh dan tombol lampiran bila ada', (tester) async {
    final auth = AuthProvider()..user = Map<String, dynamic>.from(student);
    final service = FakeStudentService()..assignmentDetail = detail(attachment: {'filename': 'soal.pdf', 'sizeBytes': 2048});
    await tester.pumpWidget(app(AssignmentDetailScreen(assignmentId: 'a1', service: service), auth));
    await tester.pump(const Duration(seconds: 1));
    expect(find.byWidgetPredicate((w) => w is SelectableText && w.data == 'Paragraf pertama.\n\nParagraf kedua yang panjang.'), findsOneWidget);
    expect(find.text('Unduh lampiran'), findsOneWidget);
    expect(find.text('soal.pdf'), findsOneWidget);
  });

  testWidgets('Detail tugas tanpa lampiran tidak menampilkan tombol unduh', (tester) async {
    final auth = AuthProvider()..user = Map<String, dynamic>.from(student);
    final service = FakeStudentService()..assignmentDetail = detail();
    await tester.pumpWidget(app(AssignmentDetailScreen(assignmentId: 'a1', service: service), auth));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Unduh lampiran'), findsNothing);
  });
}
