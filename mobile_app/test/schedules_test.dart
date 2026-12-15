import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_app/core/theme/app_theme.dart';
import 'package:mobile_app/features/admin/class_schedule_section.dart';
import 'package:mobile_app/features/lecturer/weekly_schedule_screen.dart';
import 'package:mobile_app/services/schedule_service.dart';

class FakeScheduleService extends ScheduleService {
  List<dynamic> slots = [
    {'id': 's1', 'dayOfWeek': 1, 'startTime': '08:00', 'endTime': '09:40', 'room': 'A101'},
  ];
  final created = <Map<String, dynamic>>[];
  bool conflict = false;

  @override
  Future<List<dynamic>> list(String classId) async => slots;

  @override
  Future<List<dynamic>> create(String classId, Map<String, dynamic> slot) async {
    if (conflict) {
      throw DioException(
        requestOptions: RequestOptions(path: '/admin/classes/$classId/schedules'),
        response: Response(
          requestOptions: RequestOptions(path: ''),
          statusCode: 409,
          data: {'error': {'code': 'ROOM_CONFLICT', 'message': 'Ruang A101 sudah dipakai TRPL302 TRPL 3A (Senin 08:00–09:40).'}},
        ),
      );
    }
    created.add(slot);
    slots = [...slots, {'id': 's${slots.length + 1}', ...slot}];
    return slots;
  }

  @override
  Future<List<dynamic>> weekly() async => [
    {'dayOfWeek': 1, 'items': [
      {'classId': 'c1', 'courseCode': 'TRPL301', 'courseName': 'Algoritma', 'classLabel': 'TRPL 3A', 'startTime': '08:00', 'endTime': '09:40', 'room': 'A101'},
    ]},
    for (final day in [2, 3, 4, 5, 6]) {'dayOfWeek': day, 'items': []},
  ];
}

Widget app(Widget home) => MaterialApp(theme: AppTheme.light, home: Scaffold(body: home));

void setView(WidgetTester tester) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(800, 1600);
  addTearDown(tester.view.reset);
}

Future<void> openForm(WidgetTester tester, {String start = '10:00', String end = '11:40', String room = 'b202'}) async {
  await tester.tap(find.text('Tambah'));
  await tester.pumpAndSettle();
  await tester.enterText(find.byKey(const Key('scheduleStart')), start);
  await tester.enterText(find.byKey(const Key('scheduleEnd')), end);
  await tester.enterText(find.byKey(const Key('scheduleRoom')), room);
  await tester.tap(find.byKey(const Key('scheduleSave')));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('Jadwal kelas admin: daftar slot dan tambah slot baru', (tester) async {
    setView(tester);
    final service = FakeScheduleService();
    await tester.pumpWidget(app(SingleChildScrollView(child: ClassScheduleSection(classId: 'c1', service: service))));
    await tester.pumpAndSettle();
    expect(find.text('Senin · 08:00–09:40 · A101'), findsOneWidget);

    await openForm(tester);
    expect(service.created.single, {'dayOfWeek': 1, 'startTime': '10:00', 'endTime': '11:40', 'room': 'B202'});
    expect(find.text('Senin · 10:00–11:40 · B202'), findsOneWidget);
  });

  testWidgets('Jadwal kelas admin: bentrok dari server tampil di sheet, sheet tetap terbuka', (tester) async {
    setView(tester);
    final service = FakeScheduleService()..conflict = true;
    await tester.pumpWidget(app(SingleChildScrollView(child: ClassScheduleSection(classId: 'c1', service: service))));
    await tester.pumpAndSettle();
    await openForm(tester, room: 'A101');
    expect(find.text('Ruang A101 sudah dipakai TRPL302 TRPL 3A (Senin 08:00–09:40).'), findsOneWidget);
    expect(find.byKey(const Key('scheduleSave')), findsOneWidget);
  });

  testWidgets('Jadwal kelas admin: jam selesai sebelum mulai ditolak lokal', (tester) async {
    setView(tester);
    final service = FakeScheduleService();
    await tester.pumpWidget(app(SingleChildScrollView(child: ClassScheduleSection(classId: 'c1', service: service))));
    await tester.pumpAndSettle();
    await openForm(tester, start: '11:00', end: '10:00');
    expect(find.text('Jam selesai harus setelah jam mulai.'), findsOneWidget);
    expect(service.created, isEmpty);
  });

  testWidgets('Jadwal mingguan dosen: per hari, hari kosong bertuliskan "Tidak ada kuliah."', (tester) async {
    setView(tester);
    await tester.pumpWidget(MaterialApp(theme: AppTheme.light, home: WeeklyScheduleScreen(service: FakeScheduleService())));
    await tester.pumpAndSettle();
    expect(find.text('Senin'), findsOneWidget);
    expect(find.text('Sabtu'), findsOneWidget);
    expect(find.text('TRPL301 · Algoritma'), findsOneWidget);
    expect(find.text('08:00–09:40 · TRPL 3A · A101'), findsOneWidget);
    expect(find.text('Tidak ada kuliah.'), findsNWidgets(5));
  });
}
