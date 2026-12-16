import 'dart:typed_data';
// XFile hanya dibutuhkan untuk memalsukan PlatformFile; cross_file ikut lewat file_picker.
// ignore: depend_on_referenced_packages
import 'package:cross_file/cross_file.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'support/no_home.dart';
import 'support/no_announcements.dart';
import 'package:mobile_app/core/theme/app_theme.dart';
import 'package:mobile_app/features/lecturer/assignment_form_screen.dart';
import 'package:mobile_app/features/lecturer/grading_screen.dart';
import 'package:mobile_app/features/lecturer/lecturer_course_detail_screen.dart';
import 'package:mobile_app/features/lecturer/lecturer_courses_screen.dart';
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
  Future<List<dynamic>> getClasses() async => [
    {'id': 'k1', 'course': {'code': 'TRPL301', 'name': 'Pemrograman Mobile', 'credits': 3, 'semester': 3}, 'classGroupName': 'TRPL 3A', 'period': {'label': '2026/2027 Ganjil', 'isActive': true}, 'isCoordinator': true, 'lecturers': [], 'memberCount': 30, 'schedules': []},
    {'id': 'k2', 'course': {'code': 'TRPL302', 'name': 'Basis Data', 'credits': 3, 'semester': 3}, 'classGroupName': 'TRPL 3B', 'period': {'label': '2026/2027 Ganjil', 'isActive': true}, 'isCoordinator': false, 'lecturers': [], 'memberCount': 28, 'schedules': []},
    {'id': 'k3', 'course': {'code': 'MI301', 'name': 'Web', 'credits': 2, 'semester': 3}, 'classGroupName': 'MI 3A', 'period': {'label': '2026/2027 Ganjil', 'isActive': true}, 'isCoordinator': false, 'lecturers': [], 'memberCount': 25, 'schedules': []},
  ];
  @override
  Future<List<dynamic>> getAdvisees() async => [];
  @override
  Future<Map<String, dynamic>> getSubmissions(String assignmentId) async => {
    'assignment': {'id': assignmentId, 'classId': 'k1', 'title': 'Tugas 1', 'description': 'Jelaskan arsitektur.', 'courseCode': 'IF301', 'courseName': 'Mobile', 'deadline': '2026-12-08T09:59:00.000Z', 'attachment': {'filename': 'soal-uts.pdf', 'sizeBytes': 2048}},
    'summary': {'memberCount': students.length, 'submittedCount': students.where((s) => s['submission'] != null).length, 'gradedCount': students.where((s) => s['grade'] != null).length},
    'students': students,
  };
  List<Map<String, dynamic>> students = [];

  @override
  Future<Map<String, dynamic>> getStudentSubmission(String assignmentId, String studentId) async => {
    'student': {'id': studentId, 'name': 'Ani', 'nim': '2505101001', 'removed': false},
    'submission': {'id': 'sub1', 'submittedAt': '2026-12-07T09:00:00.000Z', 'answerText': 'Jawaban essay Ani.\n\nParagraf dua.', 'file': null},
    'grade': null,
  };
  final grades = <String>[];
  @override
  Future<Map<String, dynamic>> saveGrade(String assignmentId, String studentId, double score, String? comment) async {
    grades.add('$assignmentId:$studentId:$score:$comment');
    return {'score': score, 'comment': comment};
  }

  final calls = <String>[];
  String? sentDescription;
  @override
  Future<Map<String, dynamic>> createAssignment(String classId, String title, String description, DateTime deadline) async {
    calls.add('create:$classId');
    sentDescription = description;
    return {'id': 'a9'};
  }
  @override
  Future<void> uploadAttachment(String assignmentId, PlatformFile file) async => calls.add('upload:$assignmentId:${file.name}');
}

final class FakePickedFile extends PlatformFile {
  @override
  final String name;
  final Uint8List bytes;
  FakePickedFile(this.name, this.bytes);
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

class MeetingFake extends LecturerService {
  String? url = 'https://meet.google.com/lama';
  @override
  Future<Map<String, dynamic>> getClass(String classId) async => {
    'id': 'k1', 'course': {'code': 'TRPL301', 'name': 'Mobile', 'credits': 3, 'semester': 3}, 'classGroupName': 'TRPL 3A',
    'memberCount': 3, 'lecturers': [], 'schedules': [], 'assignments': [], 'meetingUrl': url,
  };
  @override
  Future<String?> setMeetingUrl(String classId, String? meetingUrl) async => url = meetingUrl;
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
    await tester.pumpWidget(app(LecturerHomeScreen(service: FakeLecturerService(), profileService: FakeProfileService(), homeService: NoHome())));
    await tester.pump(const Duration(seconds: 1));
    // Beranda v3.1: sapaan memakai nama depan saja.
    expect(find.textContaining(', Dosen!'), findsOneWidget);
    expect(find.text('19800202'), findsOneWidget);
    expect(find.text('Kelas diampu'), findsOneWidget);
    expect(find.text('3'), findsOneWidget);
    expect(find.text('Tugas yang Anda buat'), findsOneWidget);
    expect(find.text('Belum ada tugas yang dibuat.'), findsOneWidget);
  });

  testWidgets('Pengumpulan kosong menampilkan empty state', (tester) async {
    await tester.pumpWidget(app(LecturerSubmissionListScreen(assignmentId: 'a1', service: FakeLecturerService())));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Tugas 1'), findsOneWidget);
    expect(find.text('Belum ada anggota kelas.'), findsOneWidget);
    // Detail tugas menampilkan soal dan nama lampiran.
    expect(find.text('Jelaskan arsitektur.'), findsOneWidget);
    expect(find.text('soal-uts.pdf'), findsOneWidget);
  });

  testWidgets('Kelas Saya hanya menampilkan nama MK dan kode · rombel', (tester) async {
    await tester.pumpWidget(app(LecturerCoursesScreen(service: FakeLecturerService())));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Pemrograman Mobile'), findsOneWidget);
    expect(find.text('TRPL301 · TRPL 3A'), findsOneWidget);
    // Jadwal, SKS, jumlah mahasiswa, dan label Koordinator ada di Detail kelas, bukan di daftar.
    expect(find.text('Koordinator'), findsNothing);
    expect(find.textContaining('SKS'), findsNothing);
    expect(find.textContaining('mahasiswa ·'), findsNothing);
    expect(find.text('Rombel perwalian'), findsNothing);
  });

  testWidgets('Form tugas mengirim soal panjang lalu mengunggah lampiran', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(800, 1600);
    addTearDown(tester.view.reset);
    final service = FakeLecturerService();
    List<String>? askedExtensions;
    await tester.pumpWidget(app(LecturerAssignmentFormScreen(
      classId: 'k1',
      service: service,
      initialDeadline: DateTime.now().add(const Duration(days: 2)),
      pickFile: (extensions) async {
        askedExtensions = extensions;
        return FakePickedFile('soal.pdf', Uint8List.fromList([1, 2, 3, 4]));
      },
    )));
    await tester.pump();
    final longSoal = 'x' * 5000;
    await tester.enterText(find.byKey(const Key('assignmentTitle')), 'Tugas Essay');
    await tester.enterText(find.byKey(const Key('assignmentDescription')), longSoal);
    await tester.pump();
    expect(find.text('5000/20000'), findsOneWidget);
    await tester.scrollUntilVisible(find.byKey(const Key('pickAttachment')), 300, scrollable: find.byType(Scrollable).first);
    await tester.tap(find.byKey(const Key('pickAttachment')));
    await tester.pump();
    expect(askedExtensions, ['pdf', 'docx', 'pptx']);
    expect(find.text('soal.pdf'), findsOneWidget);
    await tester.ensureVisible(find.text('Simpan'));
    await tester.pump();
    await tester.tap(find.text('Simpan'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(service.sentDescription, longSoal);
    expect(service.calls, ['create:k1', 'upload:a9:soal.pdf']);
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

  testWidgets('Daftar pengumpulan menampilkan status per mahasiswa dan ringkasan', (tester) async {
    final service = FakeLecturerService()
      ..students = [
        {'studentId': 's1', 'name': 'Ani', 'nim': '2505101001', 'removed': false, 'submission': {'id': 'x1', 'submittedAt': '2026-12-07T09:00:00.000Z', 'hasAnswer': true, 'file': null}, 'grade': {'score': 87.5, 'comment': null}},
        {'studentId': 's2', 'name': 'Budi', 'nim': '2505101002', 'removed': false, 'submission': {'id': 'x2', 'submittedAt': '2026-12-07T10:00:00.000Z', 'hasAnswer': false, 'file': {'filename': 'b.pdf', 'sizeBytes': 10}}, 'grade': null},
        {'studentId': 's3', 'name': 'Cici', 'nim': '2505101003', 'removed': false, 'submission': null, 'grade': null},
      ];
    await tester.pumpWidget(app(LecturerSubmissionListScreen(assignmentId: 'a1', service: service)));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('2/3 mengumpulkan · 1 dinilai'), findsOneWidget);
    expect(find.text('Nilai 87,5'), findsOneWidget);
    expect(find.text('Belum dinilai'), findsOneWidget);
    expect(find.text('Belum mengumpulkan'), findsOneWidget);
  });

  testWidgets('Layar penilaian menampilkan jawaban dan menyimpan skor 87,5', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(800, 1600);
    addTearDown(tester.view.reset);
    final service = FakeLecturerService();
    await tester.pumpWidget(app(GradingScreen(assignmentId: 'a1', studentId: 's1', service: service)));
    await tester.pump(const Duration(seconds: 1));
    expect(find.byWidgetPredicate((w) => w is SelectableText && w.data == 'Jawaban essay Ani.\n\nParagraf dua.'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('scoreField')), '87,5');
    await tester.enterText(find.byKey(const Key('commentField')), 'Bagus.');
    await tester.ensureVisible(find.text('Simpan nilai'));
    await tester.tap(find.text('Simpan nilai'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(service.grades, ['a1:s1:87.5:Bagus.']);
  });

  testWidgets('Skor di luar 0–100 ditolak tanpa memanggil service', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(800, 1600);
    addTearDown(tester.view.reset);
    final service = FakeLecturerService();
    await tester.pumpWidget(app(GradingScreen(assignmentId: 'a1', studentId: 's1', service: service)));
    await tester.pump(const Duration(seconds: 1));
    await tester.enterText(find.byKey(const Key('scoreField')), '120');
    await tester.ensureVisible(find.text('Simpan nilai'));
    await tester.tap(find.text('Simpan nilai'));
    await tester.pump();
    expect(find.text('Skor harus 0–100 dengan maksimal satu desimal.'), findsOneWidget);
    expect(service.grades, isEmpty);
  });

  testWidgets('Ubah link pertemuan lalu Simpan: sheet tertutup tanpa error dan link baru tampil', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(800, 1600);
    addTearDown(tester.view.reset);
    final service = MeetingFake();
    await tester.pumpWidget(app(LecturerClassDetailScreen(classId: 'k1', service: service, announcementService: NoAnnouncements())));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ubah'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('meetingUrlField')), 'https://meet.google.com/baru');
    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(service.url, 'https://meet.google.com/baru');
    expect(find.byKey(const Key('meetingUrlField')), findsNothing);
    expect(find.text('meet.google.com'), findsOneWidget);
  });
}
