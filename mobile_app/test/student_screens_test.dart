import 'dart:typed_data';
// XFile hanya dibutuhkan untuk memalsukan PlatformFile; cross_file ikut lewat file_picker.
// ignore: depend_on_referenced_packages
import 'package:cross_file/cross_file.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'support/no_home.dart';
import 'support/no_announcements.dart';
import 'package:mobile_app/core/formatters.dart';
import 'package:mobile_app/core/theme/app_theme.dart';
import 'package:file_picker/file_picker.dart';
import 'package:mobile_app/features/student/assignment_detail_screen.dart';
import 'package:mobile_app/features/student/course_detail_screen.dart';
import 'package:mobile_app/features/student/submission_review_screen.dart';
import 'package:mobile_app/features/student/courses_screen.dart';
import 'package:mobile_app/features/student/home_screen.dart';
import 'package:mobile_app/features/student/profile_screen.dart';
import 'package:mobile_app/providers/auth_provider.dart';
import 'package:mobile_app/services/attendance_service.dart';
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
  final submitted = <String>[];
  @override
  Future<Map<String, dynamic>> submit(String assignmentId, {String? answerText, PlatformFile? file, void Function(int, int)? onProgress}) async {
    submitted.add('$assignmentId:$answerText:${file?.name}');
    return {'answerText': answerText, 'file': null, 'submittedAt': '2026-12-14T08:00:00.000Z'};
  }
  @override
  Future<Map<String, dynamic>> getClassDetail(String classId) async => classDetail!;
  Map<String, dynamic>? classDetail;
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
    await tester.pumpWidget(app(HomeScreen(service: FakeStudentService(), homeService: NoHome()), auth));
    await tester.pump(const Duration(seconds: 1));
    // Beranda v3.1: sapaan memakai nama depan saja.
    expect(find.textContaining(', Budi!'), findsOneWidget);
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
    await tester.pumpWidget(app(HomeScreen(service: service, homeService: NoHome()), auth));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('-'), findsOneWidget);
    expect(find.text('Layout'), findsOneWidget);
    expect(find.byIcon(Icons.check_circle_rounded), findsOneWidget);
  });

  testWidgets('Dashboard memuat ulang profil dari server: IPK & prodi terbaru tanpa login ulang', (tester) async {
    // Data login lama: IPK 3.50, prodi kosong. Server kini: IPK 3.86, prodi Teknik Komputer.
    final auth = AuthProvider()..user = {...student, 'gpa': 3.5, 'studyProgram': null};
    final service = FakeStudentService(profile: {...student, 'gpa': 3.86, 'studyProgram': 'Teknik Komputer'});
    await tester.pumpWidget(app(HomeScreen(service: service, homeService: NoHome()), auth));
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
    expect(find.text('Tentang & kontak'), findsOneWidget);
    // Fase 4B: "Tentang & kontak" mendorong bagian keamanan ke bawah layar.
    await tester.scrollUntilVisible(find.text('Ganti Password'), 200, scrollable: find.byType(Scrollable).first);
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
    'status': 'belum', 'attachment': attachment, 'submission': null, 'grade': null,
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

  void bigView(WidgetTester tester) {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(800, 1800);
    addTearDown(tester.view.reset);
  }

  testWidgets('Periksa & Kirim nonaktif saat jawaban dan file kosong', (tester) async {
    bigView(tester);
    final auth = AuthProvider()..user = Map<String, dynamic>.from(student);
    final service = FakeStudentService()..assignmentDetail = detail();
    await tester.pumpWidget(app(AssignmentDetailScreen(assignmentId: 'a1', service: service), auth));
    await tester.pump(const Duration(seconds: 1));
    ElevatedButton? reviewButton() => tester.widget<ElevatedButton>(find.descendant(of: find.byKey(const Key('reviewButton')), matching: find.byType(ElevatedButton)));
    expect(reviewButton()!.onPressed, isNull);
    await tester.enterText(find.byKey(const Key('answerField')), 'Jawaban saya.');
    await tester.pump();
    expect(find.text('13/20000'), findsOneWidget);
    expect(reviewButton()!.onPressed, isNotNull);
  });

  testWidgets('Review: Kirim final aktif setelah dicentang dan mengirim teks sekali', (tester) async {
    bigView(tester);
    final auth = AuthProvider()..user = Map<String, dynamic>.from(student);
    final service = FakeStudentService();
    await tester.pumpWidget(app(SubmissionReviewScreen(assignmentId: 'a1', answerText: 'Jawaban final.\n\nBaris dua.', service: service), auth));
    await tester.pump();
    expect(find.byWidgetPredicate((w) => w is SelectableText && w.data == 'Jawaban final.\n\nBaris dua.'), findsOneWidget);
    final send = find.descendant(of: find.byKey(const Key('finalSubmit')), matching: find.byType(ElevatedButton));
    expect(tester.widget<ElevatedButton>(send).onPressed, isNull);
    await tester.tap(find.byKey(const Key('confirmCheck')));
    await tester.pump();
    expect(tester.widget<ElevatedButton>(send).onPressed, isNotNull);
    await tester.tap(send);
    await tester.tap(send, warnIfMissed: false);
    await tester.pump(const Duration(milliseconds: 100));
    expect(service.submitted, ['a1:Jawaban final.\n\nBaris dua.:null']);
  });

  testWidgets('Review dengan file: wajib dibuka sebelum Kirim final aktif', (tester) async {
    bigView(tester);
    final auth = AuthProvider()..user = Map<String, dynamic>.from(student);
    final opened = <String>[];
    await tester.pumpWidget(app(SubmissionReviewScreen(
      assignmentId: 'a1', file: FakeFile('jawaban.pdf'), service: FakeStudentService(),
      openFile: (file) async => opened.add(file.name),
    ), auth));
    await tester.pump();
    await tester.tap(find.byKey(const Key('confirmCheck')));
    await tester.pump();
    final send = find.descendant(of: find.byKey(const Key('finalSubmit')), matching: find.byType(ElevatedButton));
    expect(tester.widget<ElevatedButton>(send).onPressed, isNull);
    await tester.tap(find.text('Buka file'));
    await tester.pump();
    expect(opened, ['jawaban.pdf']);
    expect(tester.widget<ElevatedButton>(send).onPressed, isNotNull);
  });

  testWidgets('Sudah mengumpulkan: tanpa tombol kirim; jawaban, skor, komentar tampil', (tester) async {
    bigView(tester);
    final auth = AuthProvider()..user = Map<String, dynamic>.from(student);
    final service = FakeStudentService()..assignmentDetail = {
      ...detail(),
      'status': 'sudah',
      'submission': {'answerText': 'Jawaban terkirim.', 'file': {'filename': 'lampiran.pdf', 'sizeBytes': 2048}, 'submittedAt': '2026-12-14T08:00:00.000Z'},
      'grade': {'score': 87.5, 'comment': 'Bagus, perjelas contoh.', 'gradedAt': '2026-12-15T08:00:00.000Z'},
    };
    await tester.pumpWidget(app(AssignmentDetailScreen(assignmentId: 'a1', service: service), auth));
    await tester.pump(const Duration(seconds: 1));
    expect(find.byKey(const Key('reviewButton')), findsNothing);
    expect(find.byKey(const Key('answerField')), findsNothing);
    expect(find.byWidgetPredicate((w) => w is SelectableText && w.data == 'Jawaban terkirim.'), findsOneWidget);
    expect(find.text('lampiran.pdf'), findsOneWidget);
    expect(find.text('87,5'), findsOneWidget);
    expect(find.text('Bagus, perjelas contoh.'), findsOneWidget);
  });

  testWidgets('Detail kelas: tombol link pertemuan hanya bila ada', (tester) async {
    final auth = AuthProvider()..user = Map<String, dynamic>.from(student);
    Map<String, dynamic> klass(String? url) => {
      'id': 'k1', 'course': {'code': 'TRPL301', 'name': 'Mobile', 'credits': 3, 'semester': 3}, 'classGroupName': 'TRPL 3A',
      'period': {'label': '2026/2027 Ganjil', 'isActive': true}, 'lecturers': [], 'schedules': [], 'assignments': [], 'meetingUrl': url,
    };
    final service = FakeStudentService()..classDetail = klass('https://meet.google.com/abc-defg-hij');
    await tester.pumpWidget(app(StudentClassDetailScreen(classId: 'k1', service: service, attendanceService: NoAttendance(), announcementService: NoAnnouncements()), auth));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Buka link pertemuan'), findsOneWidget);
    service.classDetail = klass(null);
    await tester.pumpWidget(app(StudentClassDetailScreen(key: const ValueKey('b'), classId: 'k1', service: service, attendanceService: NoAttendance(), announcementService: NoAnnouncements()), auth));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Buka link pertemuan'), findsNothing);
  });
}

final class FakeFile extends PlatformFile {
  @override
  final String name;
  FakeFile(this.name);
  final Uint8List bytes = Uint8List.fromList([0x25, 0x50, 0x44, 0x46]);
  @override
  Uri get uri => Uri.parse('memory:///$name');
  @override
  XFile get xFile => XFile.fromData(bytes, name: name);
  @override
  int? lengthSync() => bytes.length;
  @override
  Future<int?> length() async => bytes.length;
  @override
  Future<Uint8List> readAsBytes() async => bytes;
  @override
  Stream<Uint8List> readAsByteStream() => Stream.value(bytes);
}

/// Presensi kosong: detail kelas tidak memanggil API sungguhan saat diuji.
class NoAttendance extends AttendanceService {
  @override
  Future<Map<String, dynamic>> getStudentAttendance(String classId) async =>
    {'openSession': null, 'history': [], 'summary': {'hadir': 0, 'izin': 0, 'sakit': 0, 'alpa': 0, 'percent': 0}};
}
