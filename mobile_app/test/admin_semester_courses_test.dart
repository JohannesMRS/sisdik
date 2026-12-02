import 'dart:async';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_app/core/theme/app_theme.dart';
import 'package:mobile_app/features/admin/semester_courses_screen.dart';
import 'package:mobile_app/services/admin_service.dart';

Map<String, dynamic> option(String id, String code, int credits, {bool selected = true, bool locked = false, bool general = false, bool other = false}) => {
  'id': id, 'code': code, 'name': 'MK $code', 'credits': credits,
  'selected': selected, 'locked': locked, 'isGeneral': general, 'otherProgram': other,
};

class FakeAdminService extends AdminService {
  final List<int> loaded = [];
  List<Object>? saved;
  bool failSave = false;
  // Respons semester 4 bisa ditahan untuk meniru jaringan lambat.
  Completer<void>? slowSemester4;

  @override
  Future<Map<String, dynamic>> getCourseOptions(String studentId, int semester) async {
    loaded.add(semester);
    if (semester == 4 && slowSemester4 != null) await slowSemester4!.future;
    if (semester == 5) return {'semester': 5, 'academicTerm': null, 'configured': false, 'options': [option('f', 'IF501', 3)]};
    if (semester != 3) return {'semester': semester, 'academicTerm': null, 'configured': false, 'options': [option('e', 'IF401', 3)]};
    return {
      'semester': 3,
      'academicTerm': '2026/2027 Ganjil',
      'configured': true,
      'options': [
        option('a', 'IF301', 3, locked: true),
        option('b', 'IF302', 3, selected: false),
        option('d', 'UM301', 2, general: true),
        option('x', 'TK301', 3, other: true),
      ],
    };
  }

  @override
  Future<Map<String, dynamic>> setSemesterCourses(String studentId, int semester, String academicTerm, List<String> courseIds) async {
    if (failSave) {
      throw DioException(
        requestOptions: RequestOptions(path: '/x'),
        response: Response(requestOptions: RequestOptions(path: '/x'), statusCode: 409, data: {
          'error': {'code': 'COURSE_HAS_SUBMISSIONS', 'message': 'IF301 tidak bisa dilepas: mahasiswa sudah mengumpulkan tugas.', 'details': []},
        }),
      );
    }
    saved = [studentId, semester, academicTerm, courseIds];
    return {'semester': semester, 'academicTerm': academicTerm, 'courseCount': courseIds.length, 'credits': 0, 'courses': []};
  }
}

Widget app(Widget home) => MaterialApp(theme: AppTheme.light, home: home);

SemesterCoursesScreen screen(FakeAdminService service) =>
    SemesterCoursesScreen(studentId: 's1', semester: 3, service: service, today: DateTime(2026, 12, 2));

void main() {
  test('pilihan tahun akademik: tahun berjalan ±1, plus nilai tersimpan', () {
    expect(academicTermChoices(DateTime(2026, 12, 2), null), [
      '2025/2026 Ganjil', '2025/2026 Genap', '2026/2027 Ganjil', '2026/2027 Genap', '2027/2028 Ganjil', '2027/2028 Genap',
    ]);
    expect(academicTermChoices(DateTime(2026, 3, 1), null).first, '2024/2025 Ganjil');
    final withSaved = academicTermChoices(DateTime(2026, 12, 2), '2020/2021 Genap');
    expect(withSaved.first, '2020/2021 Genap');
    expect(withSaved.length, 7);
  });

  testWidgets('Checklist: tanda Umum/Prodi lain, MK terkunci, dan total SKS', (tester) async {
    // Layar ponsel tinggi agar seluruh form terbangun (ListView hanya membangun item dekat area terlihat).
    tester.view.physicalSize = const Size(412, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(app(screen(FakeAdminService())));
    await tester.pump(const Duration(milliseconds: 100));
    for (final label in ['1', '2', '3', '4', '5', '6', '7', '8']) {
      expect(find.widgetWithText(ChoiceChip, label), findsOneWidget);
    }
    expect(find.text('Umum'), findsOneWidget);
    expect(find.text('Prodi lain'), findsOneWidget);
    expect(find.byIcon(Icons.lock_rounded), findsOneWidget);
    expect(find.text('Simpan (3 MK · 8 SKS)'), findsOneWidget);

    await tester.tap(find.text('MK IF302'));
    await tester.pump();
    expect(find.text('Simpan (4 MK · 11 SKS)'), findsOneWidget);

    await tester.tap(find.text('MK IF301'));
    await tester.pump();
    expect(find.text('Simpan (4 MK · 11 SKS)'), findsOneWidget);
  });

  testWidgets('Ganti chip semester memuat opsi semester itu', (tester) async {
    final service = FakeAdminService();
    await tester.pumpWidget(app(screen(service)));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.widgetWithText(ChoiceChip, '4'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(service.loaded, [3, 4]);
    expect(find.text('MK IF401'), findsOneWidget);
  });

  testWidgets('Respons semester lama yang datang belakangan tidak menimpa semester terpilih', (tester) async {
    final service = FakeAdminService()..slowSemester4 = Completer<void>();
    await tester.pumpWidget(app(screen(service)));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.widgetWithText(ChoiceChip, '4'));
    await tester.pump();
    await tester.tap(find.widgetWithText(ChoiceChip, '5'));
    await tester.pump(const Duration(milliseconds: 100));
    service.slowSemester4!.complete();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('MK IF501'), findsOneWidget);
    expect(find.text('MK IF401'), findsNothing);
  });

  testWidgets('Simpan mengirim semester, tahun akademik, dan MK tercentang', (tester) async {
    final service = FakeAdminService();
    await tester.pumpWidget(app(screen(service)));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.drag(find.byType(ListView), const Offset(0, -400));
    await tester.pump();
    await tester.tap(find.text('Simpan (3 MK · 8 SKS)'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(service.saved, ['s1', 3, '2026/2027 Ganjil', ['a', 'd', 'x']]);
  });

  testWidgets('Pesan 409 dari server ditampilkan', (tester) async {
    final service = FakeAdminService()..failSave = true;
    await tester.pumpWidget(app(screen(service)));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.drag(find.byType(ListView), const Offset(0, -400));
    await tester.pump();
    await tester.tap(find.text('Simpan (3 MK · 8 SKS)'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('IF301 tidak bisa dilepas: mahasiswa sudah mengumpulkan tugas.'), findsOneWidget);
  });
}
