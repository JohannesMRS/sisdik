import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_app/core/widgets/tonal_icon.dart';
import 'package:mobile_app/core/widgets/list_group.dart';
import 'package:provider/provider.dart';
import 'package:mobile_app/core/theme/app_theme.dart';
import 'package:mobile_app/features/admin/admin_manage_screen.dart';
import 'package:mobile_app/features/admin/student_form_screen.dart';
import 'package:mobile_app/features/admin/user_list_screen.dart';
import 'package:mobile_app/features/admin/course_list_screen.dart';
import 'package:mobile_app/providers/auth_provider.dart';
import 'package:mobile_app/services/admin_service.dart';

class ScopeFakeService extends AdminService {
  Map<String, dynamic>? created;
  String? studentProgramFilter;
  String? courseProgramFilter;

  @override
  Future<List<dynamic>> getStudents({String? q, String? studyProgramId}) async {
    studentProgramFilter = studyProgramId;
    return [];
  }

  @override
  Future<List<dynamic>> getCourses({int? semester, String? studyProgramId}) async {
    courseProgramFilter = studyProgramId;
    return [];
  }

  @override
  Future<Map<String, dynamic>> getSummary() async => {'students': 3, 'lecturers': 2, 'studyPrograms': 1, 'courses': 4, 'pendingResetRequests': 0};

  @override
  Future<List<dynamic>> getStudyPrograms() async => [
    {'id': 'p1', 'code': 'TRPL', 'name': 'Teknologi Rekayasa Perangkat Lunak', 'degreeLevel': 'D4', 'maxSemester': 8},
    {'id': 'p2', 'code': 'MI', 'name': 'Manajemen Informatika', 'degreeLevel': 'D3', 'maxSemester': 6},
  ];

  @override
  Future<List<dynamic>> getClassGroups({String? studyProgramId, int? cohortYear}) async => [
    {'id': 'g1', 'name': 'TRPL 3A', 'cohortYear': 2025, 'section': 'A'},
  ];

  @override
  Future<Map<String, dynamic>> createStudent(Map<String, dynamic> body) async {
    created = body;
    return {'id': 's1', ...body};
  }
}

AuthProvider authAs(String scope) => AuthProvider()
  ..user = {
    'role': 'admin',
    'adminScope': {
      'scope': scope,
      'studyProgram': scope == 'study_program' ? {'id': 'p1', 'code': 'TRPL', 'name': 'Teknologi Rekayasa Perangkat Lunak'} : null,
    },
  };

Widget app(AuthProvider auth, Widget home) => ChangeNotifierProvider<AuthProvider>.value(
  value: auth,
  child: MaterialApp(theme: AppTheme.light, home: home),
);

void main() {
  testWidgets('admin prodi tidak melihat menu khusus jurusan', (tester) async {
    await tester.pumpWidget(app(authAs('study_program'), AdminManageScreen(service: ScopeFakeService())));
    await tester.pumpAndSettle();
    expect(find.text('Rombel'), findsOneWidget);
    expect(find.text('Admin Prodi'), findsNothing);
    expect(find.text('Jabatan Dosen'), findsNothing);
    expect(find.text('Periode Akademik'), findsNothing);
    expect(find.text('Prodi'), findsNothing);
  });

  testWidgets('admin jurusan melihat menu khusus jurusan', (tester) async {
    await tester.pumpWidget(app(authAs('department'), AdminManageScreen(service: ScopeFakeService())));
    await tester.pumpAndSettle();
    expect(find.text('Admin Prodi'), findsOneWidget);
    expect(find.text('Jabatan Dosen'), findsOneWidget);
    expect(find.text('Periode Akademik'), findsOneWidget);
  });

  testWidgets('menu Kelola memakai ikon tonal per kategori', (tester) async {
    await tester.pumpWidget(app(authAs('department'), AdminManageScreen(service: ScopeFakeService())));
    await tester.pumpAndSettle();
    Tone toneOf(String label) => tester.widget<TonalIcon>(find.descendant(
      of: find.ancestor(of: find.text(label), matching: find.byType(ListRow)).first, matching: find.byType(TonalIcon))).tone;
    expect(toneOf('Mahasiswa'), Tone.primary);
    expect(toneOf('Peringatan Keamanan'), Tone.gold);
    expect(toneOf('Pengumuman'), Tone.success);
  });

  testWidgets('form mahasiswa admin prodi: tanpa IPK & pemilih prodi, mengirim angkatan', (tester) async {
    final service = ScopeFakeService();
    await tester.pumpWidget(app(authAs('study_program'), StudentFormScreen(service: service)));
    await tester.pumpAndSettle();
    expect(find.text('IPK'), findsNothing);
    expect(find.byKey(const Key('studyProgramField')), findsNothing);
    await tester.enterText(find.byType(TextField).at(0), 'Ani');
    await tester.enterText(find.byType(TextField).at(1), '2505101009');
    await tester.enterText(find.byType(TextField).at(2), '2025');
    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();
    expect(service.created, {'fullName': 'Ani', 'nim': '2505101009', 'cohortYear': 2025});
  });

  testWidgets('admin jurusan menyaring mahasiswa per prodi lewat chip', (tester) async {
    final service = ScopeFakeService();
    await tester.pumpWidget(app(authAs('department'), UserListScreen(role: 'student', service: service)));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(ChoiceChip, 'Semua prodi'), findsOneWidget);
    await tester.tap(find.widgetWithText(ChoiceChip, 'MI'));
    await tester.pumpAndSettle();
    expect(service.studentProgramFilter, 'p2');
    await tester.tap(find.widgetWithText(ChoiceChip, 'Semua prodi'));
    await tester.pumpAndSettle();
    expect(service.studentProgramFilter, isNull);
  });

  testWidgets('admin prodi tidak melihat chip prodi di mahasiswa', (tester) async {
    await tester.pumpWidget(app(authAs('study_program'), UserListScreen(role: 'student', service: ScopeFakeService())));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(ChoiceChip, 'Semua prodi'), findsNothing);
  });

  testWidgets('admin jurusan menyaring mata kuliah per prodi lewat chip', (tester) async {
    final service = ScopeFakeService();
    await tester.pumpWidget(app(authAs('department'), CourseListScreen(service: service)));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ChoiceChip, 'TRPL'));
    await tester.pumpAndSettle();
    expect(service.courseProgramFilter, 'p1');
  });
}
