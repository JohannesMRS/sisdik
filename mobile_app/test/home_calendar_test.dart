import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_app/core/theme/app_theme.dart';
import 'package:mobile_app/features/admin/admin_manage_screen.dart';
import 'package:mobile_app/features/calendar/calendar_manage_screen.dart';
import 'package:mobile_app/features/calendar/calendar_screen.dart';
import 'package:mobile_app/features/home/home_info_section.dart';
import 'package:mobile_app/providers/auth_provider.dart';
import 'package:mobile_app/services/admin_service.dart';
import 'package:mobile_app/services/calendar_service.dart';
import 'package:mobile_app/services/home_service.dart';
import 'package:provider/provider.dart';

class FakeHomeService extends HomeService {
  bool empty = false;
  @override
  Future<Map<String, dynamic>> getHome() async => {
    'today': '2088-10-12',
    'todaySchedule': empty ? [] : [
      {'classId': 'c1', 'courseCode': 'TRPL301', 'courseName': 'Algoritma', 'classLabel': 'TRPL 3A', 'startTime': '08:00', 'endTime': '09:40', 'room': 'A101'},
    ],
    'announcements': empty ? [] : [
      {'id': 'a1', 'title': 'Libur nasional', 'targetLabel': 'Seluruh jurusan', 'authorName': 'Admin Jurusan', 'pinned': true, 'createdAt': '2088-10-10T03:00:00Z'},
    ],
    'events': empty ? [] : [
      {'id': 'e1', 'title': 'Ujian Tengah Semester', 'kind': 'uts', 'startsOn': '2088-10-12', 'endsOn': '2088-10-16'},
      {'id': 'e2', 'title': 'Libur akhir tahun', 'kind': 'libur', 'startsOn': '2088-12-30', 'endsOn': '2089-01-02'},
    ],
  };
}

final events = [
  {'id': 'e1', 'periodId': 'p1', 'title': 'Awal perkuliahan', 'kind': 'kuliah', 'startsOn': '2088-09-01', 'endsOn': '2088-09-01', 'description': null},
  {'id': 'e2', 'periodId': 'p1', 'title': 'Ujian Tengah Semester', 'kind': 'uts', 'startsOn': '2088-10-12', 'endsOn': '2088-10-16', 'description': null},
];

class FakeCalendarService extends CalendarService {
  final created = <Map<String, dynamic>>[];
  @override
  Future<List<dynamic>> list({String? periodId}) async => events;
  @override
  Future<Map<String, dynamic>> create(Map<String, dynamic> body) async { created.add(body); return {...body, 'id': 'new'}; }
}

class FakeAdminService extends AdminService {
  @override
  Future<List<dynamic>> getPeriods() async => [{'id': 'p1', 'label': '2088/2089 Ganjil', 'isActive': true}];
  @override
  Future<Map<String, dynamic>> getSummary() async => {'students': 1, 'lecturers': 1, 'studyPrograms': 4, 'courses': 2};
}

Widget app(Widget home) => MaterialApp(theme: AppTheme.light, home: home);

void setView(WidgetTester tester) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(800, 1600);
  addTearDown(tester.view.reset);
}

void main() {
  testWidgets('Beranda: jadwal hari ini, pengumuman, dan agenda', (tester) async {
    setView(tester);
    await tester.pumpWidget(app(Scaffold(body: ListView(children: [HomeInfoSection(service: FakeHomeService(), showSchedule: true)]))));
    await tester.pumpAndSettle();
    expect(find.text('Jadwal hari ini'), findsOneWidget);
    expect(find.text('08:00–09:40 · TRPL301 · A101'), findsOneWidget);
    expect(find.text('Libur nasional'), findsOneWidget);
    expect(find.text('Lihat semua'), findsOneWidget);
    expect(find.text('UTS · 12–16 Okt'), findsOneWidget);
    expect(find.text('Libur · 30 Des–2 Jan'), findsOneWidget);
  });

  testWidgets('Beranda kosong: pesan tanpa kuliah dan tanpa pengumuman', (tester) async {
    setView(tester);
    await tester.pumpWidget(app(Scaffold(body: ListView(children: [HomeInfoSection(service: FakeHomeService()..empty = true, showSchedule: true)]))));
    await tester.pumpAndSettle();
    expect(find.text('Tidak ada kuliah hari ini.'), findsOneWidget);
    expect(find.text('Belum ada pengumuman.'), findsOneWidget);
  });

  testWidgets('Beranda admin: tanpa bagian jadwal', (tester) async {
    setView(tester);
    await tester.pumpWidget(app(Scaffold(body: ListView(children: [HomeInfoSection(service: FakeHomeService())]))));
    await tester.pumpAndSettle();
    expect(find.text('Jadwal hari ini'), findsNothing);
    expect(find.text('Libur nasional'), findsOneWidget);
  });

  testWidgets('Kalender: dikelompokkan per bulan dengan label jenis', (tester) async {
    setView(tester);
    await tester.pumpWidget(app(CalendarScreen(service: FakeCalendarService())));
    await tester.pumpAndSettle();
    expect(find.text('September 2088'), findsOneWidget);
    expect(find.text('Oktober 2088'), findsOneWidget);
    expect(find.text('Perkuliahan · 1 Sep'), findsOneWidget);
    expect(find.text('UTS · 12–16 Okt'), findsOneWidget);
  });

  testWidgets('Kelola kalender: tanggal selesai sebelum mulai ditolak; agenda valid terkirim', (tester) async {
    setView(tester);
    final service = FakeCalendarService();
    await tester.pumpWidget(app(CalendarManageScreen(service: service, adminService: FakeAdminService())));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('eventTitle')), 'UAS');
    await tester.enterText(find.byKey(const Key('eventStart')), '2088-12-14');
    await tester.enterText(find.byKey(const Key('eventEnd')), '2088-12-10');
    await tester.tap(find.byKey(const Key('eventSave')));
    await tester.pumpAndSettle();
    expect(find.text('Tanggal selesai tidak boleh sebelum tanggal mulai.'), findsOneWidget);
    expect(service.created, isEmpty);

    await tester.enterText(find.byKey(const Key('eventEnd')), '2088-12-18');
    await tester.tap(find.byKey(const Key('eventSave')));
    await tester.pumpAndSettle();
    expect(service.created.single, {
      'periodId': 'p1', 'title': 'UAS', 'kind': 'lainnya', 'startsOn': '2088-12-14', 'endsOn': '2088-12-18', 'description': null,
    });
  });

  testWidgets('Kelola: tile Kalender Akademik hanya untuk admin jurusan', (tester) async {
    setView(tester);
    Future<void> pumpAs(String scope) async {
      final auth = AuthProvider()..user = {'role': 'admin', 'adminScope': {'scope': scope}};
      await tester.pumpWidget(ChangeNotifierProvider<AuthProvider>.value(
        value: auth,
        child: MaterialApp(key: ValueKey(scope), theme: AppTheme.light, home: AdminManageScreen(service: FakeAdminService())),
      ));
      await tester.pumpAndSettle();
    }
    await pumpAs('department');
    expect(find.text('Kalender Akademik'), findsOneWidget);
    await pumpAs('study_program');
    expect(find.text('Kalender Akademik'), findsNothing);
  });
}
