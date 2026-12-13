import 'dart:async';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_app/core/theme/app_theme.dart';
import 'package:mobile_app/features/admin/reset_requests_screen.dart';
import 'package:mobile_app/features/admin/student_detail_screen.dart';
import 'package:mobile_app/features/admin/student_form_screen.dart';
import 'package:mobile_app/features/admin/user_list_screen.dart';
import 'package:mobile_app/services/admin_service.dart';

DioException conflict(String message) => DioException(
  requestOptions: RequestOptions(path: '/admin/students'),
  response: Response(
    requestOptions: RequestOptions(path: '/admin/students'),
    statusCode: 409,
    data: {'error': {'code': 'IDENTIFIER_TAKEN', 'message': message, 'details': []}},
  ),
);

class FakeAdminService extends AdminService {
  final List<String?> searches = [];
  Map<String, dynamic>? created;
  bool failCreate = false;
  int resetCalls = 0;
  bool active = true;
  List<dynamic> requests = [];

  // Pencarian 'a' bisa ditahan untuk meniru jaringan lambat.
  Completer<void>? slowSearchA;

  @override
  Future<List<dynamic>> getStudents({String? q, String? studyProgramId}) async {
    searches.add(q);
    if (q == 'a' && slowSearchA != null) {
      await slowSearchA!.future;
      return [{'id': 's7', 'name': 'Hasil Lama', 'nim': '1', 'gpa': 0, 'isActive': true, 'studyProgram': null}];
    }
    if (q == 'ab') return [{'id': 's8', 'name': 'Hasil Baru', 'nim': '2', 'gpa': 0, 'isActive': true, 'studyProgram': null}];
    return [
      {'id': 's1', 'name': 'Budi Santoso', 'nim': '2301001', 'gpa': 3.5, 'isActive': true, 'studyProgram': {'id': 'p1', 'code': 'TRPL', 'name': 'Teknologi Rekayasa Perangkat Lunak'}, 'classGroup': {'id': 'g1', 'name': 'TRPL 3A'}, 'semester': 3, 'status': 'aktif'},
      {'id': 's2', 'name': 'Dedi Pratama', 'nim': '2301003', 'gpa': 0, 'isActive': false, 'studyProgram': null},
      {'id': 's3', 'name': 'Eka Putri', 'nim': '2301004', 'gpa': 0, 'isActive': true, 'studyProgram': {'id': 'p1', 'code': 'TRPL', 'name': 'TRPL'}, 'classGroup': null, 'semester': 5, 'status': 'cuti'},
    ];
  }

  @override
  Future<List<dynamic>> getStudyPrograms() async => [
    {'id': 'p1', 'code': 'TRPL', 'name': 'Teknologi Rekayasa Perangkat Lunak', 'studentCount': 1, 'courseCount': 0},
  ];

  @override
  Future<Map<String, dynamic>> createStudent(Map<String, dynamic> body) async {
    if (failCreate) throw conflict('NIM/NIP sudah dipakai akun lain.');
    created = body;
    return {'id': 's9', ...body};
  }

  @override
  Future<Map<String, dynamic>> getStudent(String id) async => {
    'id': id, 'name': 'Budi Santoso', 'nim': '2301001', 'gpa': 3.5, 'isActive': active, 'mustChangePassword': false,
    'studyProgram': {'id': 'p1', 'code': 'TRPL', 'name': 'Teknologi Rekayasa Perangkat Lunak'},
    'classes': [
      {'id': 'k1', 'course': {'code': 'TRPL301', 'name': 'Algoritma', 'credits': 3}, 'classGroupName': 'TRPL 3A',
       'period': {'label': '2026/2027 Ganjil', 'isActive': true}, 'lecturers': [], 'memberCount': 3, 'removedAt': null},
    ],
  };

  @override
  Future<List<dynamic>> getClassGroups({String? studyProgramId, int? cohortYear}) async => [];

  @override
  Future<void> resetPassword(String userId) async => resetCalls++;

  @override
  Future<List<dynamic>> getResetRequests() async => requests;
}

Widget app(Widget home) => MaterialApp(theme: AppTheme.light, home: home);

Future<void> enterField(WidgetTester tester, int index, String value) async {
  await tester.enterText(find.byType(TextField).at(index), value);
  await tester.pump();
}

void main() {
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  testWidgets('Daftar mahasiswa: baris, status nonaktif, dan pencarian', (tester) async {
    final service = FakeAdminService();
    await tester.pumpWidget(app(UserListScreen(role: 'student', service: service)));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Budi Santoso'), findsOneWidget);
    expect(find.text('2301001 · TRPL 3A · Smt 3'), findsOneWidget);
    expect(find.text('2301003 · Belum ada prodi'), findsOneWidget);
    expect(find.text('2301004 · TRPL · Smt 5 · Cuti'), findsOneWidget);
    expect(find.textContaining('IPK'), findsNothing);
    expect(find.text('Nonaktif'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'bud');
    await tester.pump(const Duration(milliseconds: 350));
    expect(service.searches.last, 'bud');
  });

  testWidgets('Hasil pencarian lama yang datang belakangan tidak menimpa hasil baru', (tester) async {
    final service = FakeAdminService()..slowSearchA = Completer<void>();
    await tester.pumpWidget(app(UserListScreen(role: 'student', service: service)));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.enterText(find.byType(TextField), 'a');
    await tester.pump(const Duration(milliseconds: 350));
    await tester.enterText(find.byType(TextField), 'ab');
    await tester.pump(const Duration(milliseconds: 350));
    service.slowSearchA!.complete();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Hasil Baru'), findsOneWidget);
    expect(find.text('Hasil Lama'), findsNothing);
  });

  testWidgets('Form mahasiswa: validasi wajib dan angkatan', (tester) async {
    // Layar ponsel tinggi agar seluruh form terbangun (ListView hanya membangun item dekat area terlihat).
    tester.view.physicalSize = const Size(412, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(app(StudentFormScreen(service: FakeAdminService())));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.ensureVisible(find.text('Simpan'));
    await tester.tap(find.text('Simpan'));
    await tester.pump();
    expect(find.text('Nama wajib diisi.'), findsOneWidget);
    expect(find.text('NIM wajib diisi.'), findsOneWidget);
    expect(find.text('Program studi wajib dipilih.'), findsOneWidget);
    expect(find.text('Angkatan harus tahun, mis. 2025.'), findsOneWidget);
    expect(find.text('IPK'), findsNothing);
  });

  Future<void> fillValidStudent(WidgetTester tester) async {
    // Layar tinggi agar tombol Simpan ikut terbangun di ListView.
    tester.view.physicalSize = const Size(412, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pump();
    await enterField(tester, 0, 'Budi Santoso');
    await enterField(tester, 1, '2301001');
    await tester.tap(find.byKey(const Key('studyProgramField')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Teknologi Rekayasa Perangkat Lunak').last);
    await tester.pumpAndSettle();
    await enterField(tester, 2, '2025');
    await tester.ensureVisible(find.text('Simpan'));
    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();
  }

  testWidgets('Form mahasiswa: simpan valid mengirim angkatan (tanpa IPK) dan memberi tahu password awal', (tester) async {
    final service = FakeAdminService();
    await tester.pumpWidget(app(StudentFormScreen(service: service)));
    await tester.pump(const Duration(milliseconds: 100));
    await fillValidStudent(tester);
    expect(service.created, {'fullName': 'Budi Santoso', 'nim': '2301001', 'cohortYear': 2025, 'studyProgramId': 'p1'});
    expect(find.text('Akun dibuat. Password awal = NIM.'), findsOneWidget);
  });

  testWidgets('Form mahasiswa: pesan 409 dari server tampil', (tester) async {
    final service = FakeAdminService()..failCreate = true;
    await tester.pumpWidget(app(StudentFormScreen(service: service)));
    await tester.pump(const Duration(milliseconds: 100));
    await fillValidStudent(tester);
    expect(find.text('NIM/NIP sudah dipakai akun lain.'), findsOneWidget);
  });

  testWidgets('Detail mahasiswa: kelas, aksi, dan reset password', (tester) async {
    final service = FakeAdminService();
    await tester.pumpWidget(app(StudentDetailScreen(studentId: 's1', service: service)));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('TRPL301 · Algoritma'), findsOneWidget);
    expect(find.text('TRPL 3A · 2026/2027 Ganjil'), findsOneWidget);
    expect(find.text('Atur semester'), findsNothing);
    for (final label in ['Edit data', 'Reset password', 'Nonaktifkan akun']) {
      expect(find.text(label), findsOneWidget);
    }
    await tester.ensureVisible(find.text('Reset password'));
    await tester.tap(find.text('Reset password'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Reset'));
    await tester.pumpAndSettle();
    expect(service.resetCalls, 1);
    expect(find.text('Password direset ke NIM.'), findsOneWidget);
  });

  testWidgets('Detail mahasiswa nonaktif menampilkan Aktifkan akun', (tester) async {
    final service = FakeAdminService()..active = false;
    await tester.pumpWidget(app(StudentDetailScreen(studentId: 's1', service: service)));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Aktifkan akun'), findsOneWidget);
    expect(find.text('Nonaktifkan akun'), findsNothing);
  });

  testWidgets('Permintaan reset: daftar', (tester) async {
    final service = FakeAdminService()..requests = [
      {'id': 'r1', 'userId': 's1', 'name': 'Budi Santoso', 'identifier': '2301001', 'role': 'student', 'requestedAt': '2026-12-02T01:00:00.000Z'},
    ];
    await tester.pumpWidget(app(ResetRequestsScreen(service: service)));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Budi Santoso'), findsOneWidget);
    expect(find.textContaining('2301001'), findsOneWidget);
  });

  testWidgets('Permintaan reset kosong menampilkan empty state', (tester) async {
    await tester.pumpWidget(app(ResetRequestsScreen(service: FakeAdminService())));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Tidak ada permintaan reset password.'), findsOneWidget);
  });
}
