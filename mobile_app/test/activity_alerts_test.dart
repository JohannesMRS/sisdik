import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_app/core/theme/app_theme.dart';
import 'package:mobile_app/features/admin/lecturer_form_screen.dart';
import 'package:mobile_app/features/admin/security_alerts_screen.dart';
import 'package:mobile_app/features/profile/activity_screen.dart';
import 'package:mobile_app/services/admin_service.dart';
import 'package:mobile_app/services/profile_service.dart';

class FakeActivityService extends ProfileService {
  final cursors = <String?>[];
  @override
  Future<Map<String, dynamic>> myActivity({String? cursor}) async {
    cursors.add(cursor);
    if (cursor == null) {
      return {
        'items': [
          {'id': '9', 'action': 'LOGIN_SUCCESS', 'label': 'Login berhasil', 'createdAt': '2088-10-10T03:00:00Z', 'ipAddress': '10.9.9.9', 'summary': null},
          {'id': '8', 'action': 'ATTENDANCE_CHECKED_IN', 'label': 'Presensi', 'createdAt': '2088-10-09T03:00:00Z', 'ipAddress': '10.9.9.9', 'summary': 'Sesi presensi'},
        ],
        'nextCursor': '8',
      };
    }
    return {
      'items': [
        {'id': '7', 'action': 'PASSWORD_CHANGED', 'label': 'Password diubah', 'createdAt': '2088-10-01T03:00:00Z', 'ipAddress': null, 'summary': null},
      ],
      'nextCursor': null,
    };
  }
}

class FakeAlertAdminService extends AdminService {
  final days = <int>[];
  bool empty = false;
  Map<String, dynamic>? updatedLecturer;
  @override
  Future<Map<String, dynamic>> securityAlerts({int days = 7}) async {
    this.days.add(days);
    if (empty) return {'items': []};
    return {
      'items': [
        {
          'type': 'LOGIN_BURST_ACCOUNT', 'label': 'Login gagal berulang pada akun', 'count': 5, 'ipAddress': null,
          'firstAt': '2088-10-10T03:00:00Z', 'lastAt': '2088-10-10T03:08:00Z',
          'user': {'id': 'u1', 'identifier': '2205001', 'fullName': 'Ani', 'role': 'student', 'studyProgram': {'code': 'TRPL'}},
        },
        {
          'type': 'LOGIN_BURST_IP', 'label': 'Login gagal berulang dari satu IP', 'count': 7, 'ipAddress': '203.0.113.7',
          'firstAt': '2088-10-09T03:00:00Z', 'lastAt': '2088-10-09T03:05:00Z', 'user': null,
        },
      ],
    };
  }

  @override
  Future<Map<String, dynamic>> getLecturer(String id) async => {
    'id': id, 'name': 'Budi', 'nip': '1987', 'gender': null, 'email': null, 'phone': null,
    'academicTitlePrefix': null, 'academicTitleSuffix': null,
  };

  @override
  Future<Map<String, dynamic>> updateLecturer(String id, Map<String, dynamic> body) async {
    updatedLecturer = body;
    return body;
  }
}

Widget app(Widget home) => MaterialApp(theme: AppTheme.light, home: home);

void setView(WidgetTester tester) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(800, 1600);
  addTearDown(tester.view.reset);
}

void main() {
  testWidgets('Aktivitas akun: label, IP, keterangan, dan Muat lagi', (tester) async {
    setView(tester);
    final service = FakeActivityService();
    await tester.pumpWidget(app(ActivityScreen(service: service)));
    await tester.pumpAndSettle();
    expect(find.text('Bukan Anda? Segera ganti password.'), findsOneWidget);
    expect(find.text('Login berhasil'), findsOneWidget);
    expect(find.textContaining('IP 10.9.9.9'), findsNWidgets(2));
    expect(find.textContaining('Sesi presensi'), findsOneWidget);
    await tester.tap(find.text('Muat lagi'));
    await tester.pumpAndSettle();
    expect(service.cursors, [null, '8']);
    expect(find.text('Password diubah'), findsOneWidget);
    expect(find.text('Muat lagi'), findsNothing);
  });

  testWidgets('Peringatan keamanan: kartu akun & IP, filter 30 hari', (tester) async {
    setView(tester);
    final service = FakeAlertAdminService();
    await tester.pumpWidget(app(SecurityAlertsScreen(service: service)));
    await tester.pumpAndSettle();
    expect(find.text('Login gagal berulang pada akun'), findsOneWidget);
    expect(find.text('Ani · 2205001 · TRPL'), findsOneWidget);
    expect(find.textContaining('5 kali'), findsOneWidget);
    expect(find.text('IP 203.0.113.7'), findsOneWidget);
    await tester.tap(find.text('30 hari'));
    await tester.pumpAndSettle();
    expect(service.days, [7, 30]);
  });

  testWidgets('Peringatan keamanan kosong', (tester) async {
    setView(tester);
    await tester.pumpWidget(app(SecurityAlertsScreen(service: FakeAlertAdminService()..empty = true)));
    await tester.pumpAndSettle();
    expect(find.text('Tidak ada peringatan.'), findsOneWidget);
  });

  testWidgets('Form edit dosen: gelar, jenis kelamin, dan kontak ikut disimpan', (tester) async {
    setView(tester);
    final service = FakeAlertAdminService();
    await tester.pumpWidget(app(LecturerFormScreen(lecturerId: 'l1', service: service)));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('admin-title-prefix')), 'Dr.');
    await tester.enterText(find.byKey(const Key('admin-title-suffix')), 'S.Kom., M.Kom.');
    await tester.enterText(find.byKey(const Key('admin-phone')), '0812-3456-7890');
    await tester.tap(find.text('Perempuan'));
    await tester.pump();
    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();
    expect(service.updatedLecturer, {
      'fullName': 'Budi', 'nip': '1987', 'gender': 'P', 'email': '', 'phone': '0812-3456-7890',
      'academicTitlePrefix': 'Dr.', 'academicTitleSuffix': 'S.Kom., M.Kom.',
    });
  });

  testWidgets('Form edit dosen: WA tidak valid tidak dikirim', (tester) async {
    setView(tester);
    final service = FakeAlertAdminService();
    await tester.pumpWidget(app(LecturerFormScreen(lecturerId: 'l1', service: service)));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('admin-phone')), '123');
    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();
    expect(find.text('Nomor WA tidak valid.'), findsOneWidget);
    expect(service.updatedLecturer, isNull);
  });
}
