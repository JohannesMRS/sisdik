import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'support/no_announcements.dart';
import 'package:mobile_app/core/theme/app_theme.dart';
import 'package:mobile_app/features/lecturer/attendance_recap_screen.dart';
import 'package:mobile_app/features/lecturer/attendance_session_screen.dart';
import 'package:mobile_app/features/lecturer/lecturer_course_detail_screen.dart';
import 'package:mobile_app/services/attendance_service.dart';
import 'package:mobile_app/services/lecturer_service.dart';

class ClassFake extends LecturerService {
  @override
  Future<Map<String, dynamic>> getClass(String classId) async => {
    'id': 'k1', 'course': {'code': 'TRPL301', 'name': 'Mobile', 'credits': 3, 'semester': 3}, 'classGroupName': 'TRPL 3A',
    'memberCount': 3, 'lecturers': [], 'schedules': [], 'assignments': [], 'meetingUrl': null,
  };
}

class AttendanceFake extends AttendanceService {
  Map<String, dynamic>? opened;
  final statusCalls = <String>[];
  int closeCalls = 0;
  String? budiStatus;

  @override
  Future<Map<String, dynamic>> listSessions(String classId) async => {
    'openSession': null,
    'sessions': [
      {'id': 's1', 'meetingNumber': 1, 'isOpen': false, 'requireFace': false, 'openedAt': '2026-12-01T01:00:00.000Z',
        'counts': {'hadir': 2, 'izin': 0, 'sakit': 0, 'alpa': 1, 'belum': 0}},
    ],
  };

  @override
  Future<Map<String, dynamic>> openSession(String classId, {int? meetingNumber, required int durationMinutes, required bool requireFace}) async {
    opened = {'meetingNumber': meetingNumber, 'durationMinutes': durationMinutes, 'requireFace': requireFace};
    return {'id': 's2', 'meetingNumber': 2, 'code': '482913', 'isOpen': true};
  }

  @override
  Future<Map<String, dynamic>> getSession(String sessionId) async => {
    'id': sessionId, 'classId': 'k1', 'meetingNumber': 2, 'isOpen': closeCalls == 0, 'requireFace': false,
    'code': closeCalls == 0 ? '482913' : null,
    'closesAt': DateTime.now().add(const Duration(minutes: 10)).toUtc().toIso8601String(),
    'students': [
      {'studentId': 'a', 'name': 'Ani', 'nim': '2505101001', 'status': 'hadir', 'method': 'code'},
      {'studentId': 'b', 'name': 'Budi', 'nim': '2505101002', 'status': budiStatus, 'method': null},
      {'studentId': 'c', 'name': 'Cici', 'nim': '2505101003', 'status': null, 'method': null},
    ],
  };

  @override
  Future<void> setStatus(String sessionId, String studentId, String status) async {
    statusCalls.add('$studentId:$status');
    if (studentId == 'b') budiStatus = status;
  }

  @override
  Future<void> closeSession(String sessionId) async => closeCalls++;

  @override
  Future<Map<String, dynamic>> getRecap(String classId) async => {
    'sessions': [{'id': 's1', 'meetingNumber': 1}, {'id': 's2', 'meetingNumber': 2}],
    'students': [
      {'studentId': 'a', 'name': 'Ani', 'nim': '2505101001', 'hadir': 1, 'izin': 0, 'sakit': 0, 'alpa': 1, 'percent': 50},
    ],
  };
}

Widget app(Widget child) => MaterialApp(theme: AppTheme.light, home: child);

void setView(WidgetTester tester) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(800, 1600);
  addTearDown(tester.view.reset);
}

void main() {
  testWidgets('Detail kelas: sheet Buka presensi mengirim pertemuan, durasi, dan wajib wajah', (tester) async {
    setView(tester);
    final attendance = AttendanceFake();
    String? pushed;
    await tester.pumpWidget(app(LecturerClassDetailScreen(
      announcementService: NoAnnouncements(),
      classId: 'k1', service: ClassFake(), attendanceService: attendance, openSessionScreen: (id) async => pushed = id,
    )));
    await tester.pumpAndSettle();
    expect(find.text('Pertemuan 1'), findsOneWidget);
    expect(find.text('2 hadir · 1 alpa'), findsOneWidget);

    await tester.ensureVisible(find.text('Buka presensi'));
    await tester.tap(find.text('Buka presensi'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('meetingNumberField')), '2');
    await tester.tap(find.text('30 menit'));
    await tester.tap(find.byKey(const Key('requireFaceSwitch')));
    await tester.pump();
    await tester.tap(find.text('Mulai presensi'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(attendance.opened, {'meetingNumber': 2, 'durationMinutes': 30, 'requireFace': true});
    expect(pushed, 's2');
  });

  testWidgets('Layar sesi: kode, jumlah hadir, ubah status, dan tutup sesi', (tester) async {
    setView(tester);
    final attendance = AttendanceFake();
    await tester.pumpWidget(app(AttendanceSessionScreen(sessionId: 's2', service: attendance)));
    await tester.pumpAndSettle();
    expect(find.text('482 913'), findsOneWidget);
    expect(find.text('1/3 hadir'), findsOneWidget);

    await tester.tap(find.text('Budi'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Izin'));
    await tester.pumpAndSettle();
    expect(attendance.statusCalls, ['b:izin']);

    await tester.ensureVisible(find.text('Tutup sekarang'));
    await tester.tap(find.text('Tutup sekarang'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tutup'));
    await tester.pumpAndSettle();
    expect(attendance.closeCalls, 1);
    expect(find.text('482 913'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Rekap menampilkan persentase kehadiran', (tester) async {
    setView(tester);
    await tester.pumpWidget(app(AttendanceRecapScreen(classId: 'k1', service: AttendanceFake())));
    await tester.pumpAndSettle();
    expect(find.text('Ani'), findsOneWidget);
    expect(find.text('50%'), findsOneWidget);
    expect(find.text('2 pertemuan'), findsOneWidget);
  });
}
