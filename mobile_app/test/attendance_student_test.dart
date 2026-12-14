import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_app/core/theme/app_theme.dart';
import 'package:mobile_app/features/student/attendance_card.dart';
import 'package:mobile_app/routes/app_router.dart';
import 'package:mobile_app/services/attendance_service.dart';

class StudentAttendanceFake extends AttendanceService {
  Map<String, dynamic>? live;
  final checkIns = <Map<String, dynamic>>[];
  String? failCode;

  @override
  Future<Map<String, dynamic>> getStudentAttendance(String classId) async => {
    'openSession': live,
    'history': [
      {'meetingNumber': 1, 'openedAt': '2026-12-01T01:00:00.000Z', 'status': 'hadir'},
      {'meetingNumber': 2, 'openedAt': '2026-12-08T01:00:00.000Z', 'status': 'alpa'},
    ],
    'summary': {'hadir': 1, 'izin': 0, 'sakit': 0, 'alpa': 1, 'percent': 50},
  };

  @override
  Future<Map<String, dynamic>> checkIn(String sessionId, String code, {FaceCapture? face}) async {
    if (failCode != null) {
      final request = RequestOptions(path: '/x');
      throw DioException(requestOptions: request, response: Response(requestOptions: request, statusCode: 400,
        data: {'error': {'code': failCode, 'message': 'Kode presensi salah.'}}));
    }
    checkIns.add({'sessionId': sessionId, 'code': code, 'face': face});
    live = {...live!, 'recorded': 'hadir'};
    return {'status': 'hadir', 'method': face == null ? 'code' : 'code_face'};
  }
}

Map<String, dynamic> session({bool requireFace = false, String? recorded}) => {
  'id': 'sess1', 'meetingNumber': 3, 'requireFace': requireFace, 'recorded': recorded,
  'closesAt': DateTime.now().add(const Duration(minutes: 10)).toUtc().toIso8601String(),
};

Widget app(Widget child) => MaterialApp(theme: AppTheme.light, home: Scaffold(body: SingleChildScrollView(child: child)));

void setView(WidgetTester tester) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(800, 1600);
  addTearDown(tester.view.reset);
}

void main() {
  testWidgets('Tanpa sesi terbuka: kartu isi kode tidak tampil, riwayat dan persen tampil', (tester) async {
    setView(tester);
    await tester.pumpWidget(app(AttendanceSection(classId: 'k1', service: StudentAttendanceFake())));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('attendanceCodeField')), findsNothing);
    expect(find.text('50%'), findsOneWidget);
    expect(find.text('Pertemuan 1'), findsOneWidget);
    expect(find.text('Alpa'), findsOneWidget);
  });

  testWidgets('Check-in tanpa wajah: tombol Hadir aktif setelah 6 digit lalu memanggil service', (tester) async {
    setView(tester);
    final service = StudentAttendanceFake()..live = session();
    await tester.pumpWidget(app(AttendanceSection(classId: 'k1', service: service)));
    await tester.pumpAndSettle();
    expect(find.text('Presensi pertemuan 3 dibuka'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('attendanceCodeField')), '48291');
    await tester.pump();
    await tester.tap(find.byKey(const Key('attendanceSubmit')));
    await tester.pump();
    expect(service.checkIns, isEmpty);
    await tester.enterText(find.byKey(const Key('attendanceCodeField')), '482913');
    await tester.pump();
    await tester.tap(find.byKey(const Key('attendanceSubmit')));
    await tester.pumpAndSettle();
    expect(service.checkIns.single['code'], '482913');
    expect(service.checkIns.single['face'], isNull);
    expect(find.text('Anda tercatat Hadir'), findsOneWidget);
  });

  testWidgets('Wajib wajah: memanggil kamera capture lalu mengirim foto', (tester) async {
    setView(tester);
    final service = StudentAttendanceFake()..live = session(requireFace: true);
    var captured = 0;
    await tester.pumpWidget(app(AttendanceSection(classId: 'k1', service: service, captureFace: () async {
      captured++;
      return const FaceCapture(challengeId: 'ch1', selfie: [1], selfieTurn: [2]);
    })));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('attendanceCodeField')), '482913');
    await tester.pump();
    await tester.tap(find.text('Lanjut verifikasi wajah'));
    await tester.pumpAndSettle();
    expect(captured, 1);
    expect((service.checkIns.single['face'] as FaceCapture).challengeId, 'ch1');
    expect(find.text('Anda tercatat Hadir'), findsOneWidget);
  });

  testWidgets('Sudah tercatat menampilkan status, error kode salah ditampilkan', (tester) async {
    setView(tester);
    await tester.pumpWidget(app(AttendanceSection(classId: 'k1', service: StudentAttendanceFake()..live = session(recorded: 'izin'))));
    await tester.pumpAndSettle();
    expect(find.text('Anda tercatat Izin'), findsOneWidget);
    expect(find.byKey(const Key('attendanceCodeField')), findsNothing);

    final failing = StudentAttendanceFake()..live = session()..failCode = 'INVALID_CODE';
    await tester.pumpWidget(app(AttendanceSection(key: const Key('b'), classId: 'k1', service: failing)));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('attendanceCodeField')), '000000');
    await tester.pump();
    await tester.tap(find.byKey(const Key('attendanceSubmit')));
    await tester.pumpAndSettle();
    expect(find.text('Kode presensi salah.'), findsOneWidget);
  });

  test('Rute kamera mode capture boleh dibuka saat sudah login', () {
    expect(authenticatedRedirect('/face', 'capture'), isNull);
  });
}
