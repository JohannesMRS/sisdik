import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_app/core/theme/app_theme.dart';
import 'package:mobile_app/features/admin/class_detail_screen.dart';
import 'package:mobile_app/features/admin/class_group_classes_screen.dart';
import 'package:mobile_app/services/schedule_service.dart';
import 'package:mobile_app/services/admin_service.dart';

class ClassesFakeService extends AdminService {
  bool withPeriod = true;
  List<Map<String, dynamic>>? opened;
  final removed = <String>[];

  @override
  Future<Map<String, dynamic>> getGroupClasses(String groupId) async => withPeriod
      ? {
          'period': {'id': 'p', 'label': '2026/2027 Ganjil'},
          'semester': 3,
          'classes': [
            {'id': 'k1', 'course': {'id': 'c0', 'code': 'TRPL301', 'name': 'Algoritma', 'credits': 3},
             'lecturers': [{'id': 'l1', 'name': 'Dosen Satu', 'isCoordinator': true}], 'memberCount': 3, 'assignmentCount': 0},
          ],
          'offerableCourses': [{'id': 'c1', 'code': 'TRPL302', 'name': 'Mobile', 'credits': 3, 'isGeneral': false}],
        }
      : {'period': null, 'semester': null, 'classes': [], 'offerableCourses': []};

  @override
  Future<List<dynamic>> getLecturers({String? q}) async => [
    {'id': 'l1', 'name': 'Dosen Satu', 'nip': '1', 'isActive': true},
    {'id': 'l2', 'name': 'Dosen Dua', 'nip': '2', 'isActive': true},
  ];

  @override
  Future<Map<String, dynamic>> openClasses(String groupId, List<Map<String, dynamic>> courses) async {
    opened = courses;
    return {'created': courses.length};
  }

  @override
  Future<Map<String, dynamic>> getClass(String id) async => {
    'id': id,
    'course': {'code': 'TRPL301', 'name': 'Algoritma', 'credits': 3},
    'classGroup': {'id': 'g', 'name': 'TRPL 3A'},
    'period': {'label': '2026/2027 Ganjil', 'isActive': true},
    'lecturers': [{'id': 'l1', 'name': 'Dosen Satu', 'isCoordinator': true}],
    'members': [
      {'id': 's1', 'nim': '2505101001', 'name': 'Ahmad', 'source': 'rombel', 'removedAt': null},
      {'id': 's2', 'nim': '2505101002', 'name': 'Bunga', 'source': 'rombel', 'removedAt': '2026-12-01T00:00:00Z'},
    ],
    'assignmentCount': 0,
  };

  @override
  Future<Map<String, dynamic>> removeClassMember(String classId, String studentId) async {
    removed.add(studentId);
    return getClass(classId);
  }
}

Widget app(Widget home) => MaterialApp(theme: AppTheme.light, home: home);

class _NoSchedules extends ScheduleService {
  @override
  Future<List<dynamic>> list(String classId) async => [];
}

void main() {
  testWidgets('buka kelas: Simpan nonaktif sampai koordinator dipilih', (tester) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final service = ClassesFakeService();
    await tester.pumpWidget(app(ClassGroupClassesScreen(groupId: 'g', service: service)));
    await tester.pumpAndSettle();
    expect(find.text('TRPL301 · Algoritma'), findsOneWidget);
    await tester.tap(find.byKey(const Key('offer-c1')));
    await tester.pumpAndSettle();
    final save = find.byKey(const Key('openClassesButton'));
    await tester.tap(save, warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(service.opened, isNull);
    await tester.tap(find.widgetWithText(FilterChip, 'Dosen Dua'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ChoiceChip, 'Dosen Dua'));
    await tester.pumpAndSettle();
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(service.opened, [{'courseId': 'c1', 'lecturerIds': ['l2'], 'coordinatorId': 'l2'}]);
  });

  testWidgets('tanpa periode aktif menampilkan pesan', (tester) async {
    await tester.pumpWidget(app(ClassGroupClassesScreen(groupId: 'g', service: ClassesFakeService()..withPeriod = false)));
    await tester.pumpAndSettle();
    expect(find.text('Belum ada periode aktif. Minta admin jurusan mengaktifkan periode.'), findsOneWidget);
  });

  testWidgets('detail kelas memisahkan anggota dikeluarkan dan bisa mengeluarkan anggota', (tester) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final service = ClassesFakeService();
    await tester.pumpWidget(app(ClassDetailScreen(classId: 'k1', service: service, scheduleService: _NoSchedules())));
    await tester.pumpAndSettle();
    expect(find.text('Koordinator'), findsOneWidget);
    expect(find.text('Dikeluarkan (1)'), findsOneWidget);
    await tester.tap(find.byTooltip('Keluarkan Ahmad'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Keluarkan'));
    await tester.pumpAndSettle();
    expect(service.removed, ['s1']);
  });
}
