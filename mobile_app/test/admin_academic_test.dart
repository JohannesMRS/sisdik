import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_app/core/theme/app_theme.dart';
import 'package:mobile_app/features/admin/course_detail_screen.dart';
import 'package:mobile_app/features/admin/course_form_screen.dart';
import 'package:mobile_app/features/admin/course_list_screen.dart';
import 'package:mobile_app/features/admin/study_program_list_screen.dart';
import 'package:mobile_app/services/admin_service.dart';

DioException conflict(String code, String message) => DioException(
  requestOptions: RequestOptions(path: '/x'),
  response: Response(requestOptions: RequestOptions(path: '/x'), statusCode: 409, data: {
    'error': {'code': code, 'message': message, 'details': []},
  }),
);

const trpl = {'id': 'p1', 'code': 'TRPL', 'name': 'Teknologi Rekayasa Perangkat Lunak', 'studentCount': 12, 'courseCount': 9};

class FakeAdminService extends AdminService {
  final List<List<Object?>> courseQueries = [];
  Map<String, dynamic>? createdCourse;
  bool locked = false;

  @override
  Future<List<dynamic>> getStudyPrograms() async => [Map<String, dynamic>.from(trpl)];

  @override
  Future<void> deleteStudyProgram(String id) async =>
      throw conflict('STUDY_PROGRAM_IN_USE', 'Program studi masih dipakai mahasiswa atau mata kuliah sehingga tidak bisa dihapus.');

  @override
  Future<List<dynamic>> getCourses({int? semester, String? studyProgramId}) async {
    courseQueries.add([semester, studyProgramId]);
    return [
      {'id': 'c1', 'code': 'IF301', 'name': 'Pemrograman Mobile', 'credits': 3, 'semester': 3, 'studyProgram': {'id': 'p1', 'code': 'TRPL', 'name': 'TRPL'}, 'lecturerCount': 1, 'studentCount': 4},
    ];
  }

  @override
  Future<Map<String, dynamic>> createCourse(Map<String, dynamic> body) async {
    createdCourse = body;
    return {'id': 'c9', ...body};
  }

  @override
  Future<Map<String, dynamic>> getCourse(String id) async => {
    'id': id, 'code': 'IF301', 'name': 'Pemrograman Mobile', 'credits': 3, 'semester': 3,
    'studyProgram': {'id': 'p1', 'code': 'TRPL', 'name': 'Teknologi Rekayasa Perangkat Lunak'},
    'lecturerCount': 1, 'studentCount': 4, 'locked': locked,
    'classes': [
      {'id': 'k1', 'course': {'code': 'IF301', 'name': 'Pemrograman Mobile'}, 'classGroupName': 'TRPL 3A',
       'period': {'label': '2026/2027 Ganjil', 'isActive': true},
       'lecturers': [{'name': 'Dr. Rina Wati', 'isCoordinator': true}], 'memberCount': 4},
    ],
  };

  @override
  Future<List<dynamic>> getLecturers({String? q}) async => [
    {'id': 'l1', 'name': 'Dr. Rina Wati', 'nip': '1980', 'isActive': true, 'courseCount': 1},
    {'id': 'l2', 'name': 'Andi Saputra', 'nip': '1987', 'isActive': true, 'courseCount': 0},
    {'id': 'l3', 'name': 'Dosen Nonaktif', 'nip': '1990', 'isActive': false, 'courseCount': 0},
  ];
}

Widget app(Widget home) => MaterialApp(theme: AppTheme.light, home: home);

void main() {
  testWidgets('Daftar prodi: kode, nama, jumlah, dan pesan 409 saat hapus', (tester) async {
    await tester.pumpWidget(app(StudyProgramListScreen(service: FakeAdminService())));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('TRPL'), findsOneWidget);
    expect(find.text('Teknologi Rekayasa Perangkat Lunak'), findsOneWidget);
    expect(find.text('12 mahasiswa · 9 MK'), findsOneWidget);
    await tester.tap(find.byTooltip('Hapus prodi'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hapus'));
    await tester.pumpAndSettle();
    expect(find.text('Program studi masih dipakai mahasiswa atau mata kuliah sehingga tidak bisa dihapus.'), findsOneWidget);
  });

  testWidgets('Form MK baru: Umum sebagai pilihan pertama dan dikirim sebagai null', (tester) async {
    final service = FakeAdminService();
    await tester.pumpWidget(app(CourseFormScreen(service: service)));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Umum (semua prodi)'), findsOneWidget);
    await tester.enterText(find.byType(TextField).at(0), 'um101');
    await tester.enterText(find.byType(TextField).at(1), 'Pancasila');
    await tester.drag(find.byType(ListView), const Offset(0, -400));
    await tester.pump();
    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();
    expect(service.createdCourse, {'code': 'um101', 'name': 'Pancasila', 'credits': 3, 'semester': 1, 'studyProgramId': null});
  });

  testWidgets('Form MK terkunci: semester & prodi tidak bisa diubah', (tester) async {
    final service = FakeAdminService()..locked = true;
    await tester.pumpWidget(app(CourseFormScreen(courseId: 'c1', service: service)));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Semester dan prodi terkunci karena MK sudah dipakai.'), findsOneWidget);
    await tester.tap(find.byKey(const Key('semesterField')));
    await tester.pumpAndSettle();
    expect(find.text('Semester 8'), findsNothing);
  });

  testWidgets('Detail MK: menampilkan kelas beserta koordinator; tanpa tombol tambah dosen', (tester) async {
    final service = FakeAdminService();
    await tester.pumpWidget(app(AdminCourseDetailScreen(courseId: 'c1', service: service)));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('IF301 · Pemrograman Mobile'), findsOneWidget);
    expect(find.text('TRPL 3A · 2026/2027 Ganjil · Dr. Rina Wati (Koordinator)'), findsOneWidget);
    expect(find.text('Tambah'), findsNothing);
  });

  testWidgets('Daftar MK: filter semester dan prodi dikirim ke API', (tester) async {
    final service = FakeAdminService();
    await tester.pumpWidget(app(CourseListScreen(service: service)));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Pemrograman Mobile'), findsOneWidget);
    await tester.tap(find.widgetWithText(ChoiceChip, '3'));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.widgetWithText(ChoiceChip, 'TRPL'));
    await tester.pumpAndSettle();
    expect(service.courseQueries.last, [3, 'p1']);
  });
}
