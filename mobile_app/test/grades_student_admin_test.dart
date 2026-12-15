import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'support/no_announcements.dart';
import 'package:mobile_app/core/theme/app_theme.dart';
import 'package:mobile_app/features/admin/grade_import_screen.dart';
import 'package:mobile_app/features/student/course_detail_screen.dart';
import 'package:mobile_app/features/student/transcript_screen.dart';
import 'package:mobile_app/services/admin_service.dart';
import 'package:mobile_app/services/attendance_service.dart';
import 'package:mobile_app/services/student_service.dart';

class TranscriptFake extends StudentService {
  Map<String, dynamic> transcript = {
    'gpa': 2.0, 'totalCredits': 9,
    'semesters': [
      {'period': {'label': '2024/2025 Ganjil'}, 'ips': 2.4, 'credits': 5, 'courses': [
        {'code': 'TRPL101', 'name': 'Algoritma', 'credits': 3, 'score': 90, 'letter': 'A', 'source': 'import', 'repeated': true},
        {'code': 'TRPL102', 'name': 'Basis Data', 'credits': 2, 'score': 30, 'letter': 'E', 'source': 'import', 'repeated': false},
      ]},
      {'period': {'label': '2024/2025 Genap'}, 'ips': 2.57, 'credits': 7, 'courses': [
        {'code': 'TRPL101', 'name': 'Algoritma', 'credits': 3, 'score': 65, 'letter': 'C', 'source': 'class', 'repeated': false},
        {'code': 'TRPL201', 'name': 'Jaringan', 'credits': 4, 'score': null, 'letter': 'B', 'source': 'import', 'repeated': false},
      ]},
    ],
  };
  Map<String, dynamic>? finalGrade;

  @override
  Future<Map<String, dynamic>> getTranscript() async => transcript;

  @override
  Future<Map<String, dynamic>> getClassDetail(String classId) async => {
    'id': classId, 'course': {'code': 'TRPL301', 'name': 'Algoritma', 'credits': 3, 'semester': 3}, 'classGroupName': 'TRPL 3A',
    'lecturers': [], 'schedules': [], 'assignments': [], 'meetingUrl': null, 'finalGrade': finalGrade,
  };
}

class NoAttendance extends AttendanceService {
  @override
  Future<Map<String, dynamic>> getStudentAttendance(String classId) async =>
    {'openSession': null, 'history': [], 'summary': {'hadir': 0, 'izin': 0, 'sakit': 0, 'alpa': 0, 'percent': 0}};
}

class ImportFake extends AdminService {
  final calls = <bool>[];
  bool failPreview = false;

  @override
  Future<Map<String, dynamic>> importGrades({required List<int> bytes, required String filename, required bool dryRun}) async {
    calls.add(dryRun);
    if (dryRun && failPreview) {
      final request = RequestOptions(path: '/admin/grade-imports');
      throw DioException(requestOptions: request, response: Response(requestOptions: request, statusCode: 400, data: {
        'error': {'code': 'IMPORT_INVALID', 'message': 'File import berisi kesalahan.', 'details': [
          {'line': 3, 'field': 'kode_mk', 'message': 'MK TRPL999 belum ada di katalog.'},
        ]},
      }));
    }
    return dryRun
      ? {'rows': 1, 'preview': [{'nim': '2405101001', 'name': 'Ani', 'courseCode': 'TRPL101', 'period': '2024/2025 Ganjil', 'score': 85, 'letter': 'A'}]}
      : {'batchId': 'b1', 'rows': 1};
  }

  @override
  Future<List<dynamic>> listGradeImports() async => [];
}

Widget app(Widget home) => MaterialApp(theme: AppTheme.light, home: home);

void setView(WidgetTester tester) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(800, 1600);
  addTearDown(tester.view.reset);
}

void main() {
  testWidgets('Transkrip: IPK, SKS, IPS per semester, MK diulang ditandai', (tester) async {
    setView(tester);
    await tester.pumpWidget(app(TranscriptScreen(service: TranscriptFake())));
    await tester.pumpAndSettle();
    expect(find.text('2.00'), findsOneWidget);
    expect(find.text('9'), findsOneWidget);
    expect(find.text('2024/2025 Ganjil'), findsOneWidget);
    expect(find.text('IPS 2.40 · 5 SKS'), findsOneWidget);
    expect(find.text('IPS 2.57 · 7 SKS'), findsOneWidget);
    expect(find.text('diulang'), findsOneWidget);
    expect(find.text('B'), findsOneWidget);
  });

  testWidgets('Transkrip kosong: IPK "-" dan pesan belum ada nilai', (tester) async {
    setView(tester);
    final service = TranscriptFake()..transcript = {'gpa': null, 'totalCredits': 0, 'semesters': []};
    await tester.pumpWidget(app(TranscriptScreen(service: service)));
    await tester.pumpAndSettle();
    expect(find.text('-'), findsOneWidget);
    expect(find.text('Belum ada nilai yang disahkan.'), findsOneWidget);
  });

  testWidgets('Detail kelas menampilkan nilai akhir hanya bila ada', (tester) async {
    setView(tester);
    final service = TranscriptFake();
    await tester.pumpWidget(app(StudentClassDetailScreen(classId: 'k1', service: service, attendanceService: NoAttendance(), announcementService: NoAnnouncements())));
    await tester.pumpAndSettle();
    expect(find.text('Nilai akhir'), findsNothing);

    service.finalGrade = {'score': 85.5, 'letter': 'A'};
    await tester.pumpWidget(app(StudentClassDetailScreen(key: const Key('b'), classId: 'k1', service: service, attendanceService: NoAttendance(), announcementService: NoAnnouncements())));
    await tester.pumpAndSettle();
    expect(find.text('Nilai akhir'), findsOneWidget);
    expect(find.text('A · 85,5'), findsOneWidget);
  });

  testWidgets('Import nilai: error per baris menonaktifkan Kirim; pratinjau valid lalu kirim', (tester) async {
    setView(tester);
    final service = ImportFake()..failPreview = true;
    await tester.pumpWidget(app(GradeImportScreen(service: service, pickCsv: () async => (name: 'nilai.csv', bytes: [1, 2, 3]))));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pilih file CSV'));
    await tester.pumpAndSettle();
    expect(find.text('Baris 3 · kode_mk: MK TRPL999 belum ada di katalog.'), findsOneWidget);
    final submit = tester.widget<ElevatedButton>(find.descendant(of: find.byKey(const Key('gradeImportSubmit')), matching: find.byType(ElevatedButton)));
    expect(submit.onPressed, isNull);

    service.failPreview = false;
    await tester.tap(find.text('Pilih file CSV'));
    await tester.pumpAndSettle();
    expect(find.text('Ani · TRPL101'), findsOneWidget);
    await tester.tap(find.byKey(const Key('gradeImportSubmit')));
    await tester.pumpAndSettle();
    expect(service.calls, [true, true, false]);
    expect(find.text('1 nilai dikirim. Menunggu pengesahan Kaprodi.'), findsOneWidget);
  });
}
