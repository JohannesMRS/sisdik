import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_app/main.dart';
import 'package:mobile_app/providers/auth_provider.dart';
import 'package:mobile_app/features/main_shell_screen.dart';
import 'package:mobile_app/routes/app_router.dart';
import 'package:mobile_app/core/api_client.dart';
import 'package:mobile_app/features/auth/face_camera_screen.dart';
import 'package:mobile_app/features/auth/face_enrollment_section.dart';
import 'package:provider/provider.dart';

void main() {
  testWidgets('Layar login SISDIK ditampilkan', (WidgetTester tester) async {
    final auth = AuthProvider();
    auth.status = AuthStatus.unauthenticated;

    await tester.pumpWidget(MyApp(auth: auth));
    // Ilustrasi login beranimasi berulang, jadi pumpAndSettle tidak pernah selesai.
    await tester.pump(const Duration(seconds: 1));

    expect(find.text('SISDIK'), findsOneWidget);
    expect(find.text('Masuk'), findsOneWidget);
  });

  testWidgets('Router tidak dibuat ulang saat AuthProvider memberi notifikasi (mis. foto dimuat)', (tester) async {
    final auth = AuthProvider();
    auth.status = AuthStatus.unauthenticated;
    await tester.pumpWidget(MyApp(auth: auth));
    await tester.pump(const Duration(seconds: 1));
    final before = tester.widget<MaterialApp>(find.byType(MaterialApp)).routerConfig;
    auth.notifyListeners();
    await tester.pump(const Duration(milliseconds: 100));
    final after = tester.widget<MaterialApp>(find.byType(MaterialApp)).routerConfig;
    expect(identical(before, after), isTrue);
  });

  test('Login wajah mengalihkan pengguna terautentikasi ke Home', () {
    expect(authenticatedRedirect('/face', 'login'), '/home');
    expect(authenticatedRedirect('/face', null), '/home');
    expect(authenticatedRedirect('/face', 'enroll'), isNull);
  });

  test('Pengguna login boleh membuka ganti password dari Profil', () {
    expect(authenticatedRedirect('/change-password', null), isNull);
    expect(authenticatedRedirect('/login', null), '/home');
  });

  test('401 dari login publik tidak dianggap sesi kedaluwarsa', () {
    expect(shouldExpireSessionFor401('/api/v1/auth/face/verify'), isFalse);
    expect(shouldExpireSessionFor401('/api/v1/auth/login'), isFalse);
    expect(shouldExpireSessionFor401('/api/v1/auth/biometric/login'), isFalse);
    expect(shouldExpireSessionFor401('/api/v1/me'), isTrue);
  });

  DioException apiError(int status, [Object? data]) {
    final options = RequestOptions(path: '/x');
    return DioException(
      requestOptions: options,
      type: DioExceptionType.badResponse,
      response: Response(
        requestOptions: options,
        statusCode: status,
        data: data,
      ),
    );
  }

  test(
    'mapError menampilkan pesan 4xx dari server dan menyembunyikan detail 5xx',
    () {
      const conflict =
          'Tugas sudah memiliki pengumpulan dan tidak dapat dihapus.';
      expect(
        ApiClient.mapError(
          apiError(409, {
            'error': {
              'code': 'ASSIGNMENT_HAS_SUBMISSIONS',
              'message': conflict,
            },
          }),
        ),
        conflict,
      );
      expect(
        ApiClient.mapError(apiError(400)),
        'Terjadi kesalahan. Coba lagi.',
      );
      expect(ApiClient.mapError(apiError(404)), 'Data tidak ditemukan.');
      expect(
        ApiClient.mapError(
          apiError(500, {
            'error': {'message': 'detail teknis'},
          }),
        ),
        'Terjadi gangguan pada server. Coba lagi sebentar lagi.',
      );
    },
  );

  test('Instruksi liveness mengikuti arah tantangan server', () {
    expect(faceTurnPrompt('left'), contains('KIRI'));
    expect(faceTurnPrompt('right'), contains('KANAN'));
    expect(faceLoginRetryCodes, contains('FACE_LIVENESS_FAILED'));
    expect(faceLoginRetryCodes, contains('FACE_CHALLENGE_INVALID'));
  });

  Widget faceSection(bool enrolled, {bool online = true}) =>
      ChangeNotifierProvider<AuthProvider>(
        create: (_) => AuthProvider(),
        child: MaterialApp(
          home: Scaffold(
            body: FaceEnrollmentSection(
              enrolled: enrolled,
              onChanged: () {},
              checkAvailability: () async => online,
            ),
          ),
        ),
      );

  testWidgets('Profil: wajah belum terdaftar hanya menampilkan tombol daftar', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(faceSection(false));
    await tester.pump();
    expect(find.text('Wajah belum terdaftar'), findsOneWidget);
    expect(find.text('Daftarkan Wajah'), findsOneWidget);
    expect(find.text('Hapus Data Wajah'), findsNothing);
  });

  testWidgets(
    'Profil: wajah terdaftar menampilkan daftar ulang dan hapus dengan konfirmasi',
    (WidgetTester tester) async {
      await tester.pumpWidget(faceSection(true));
      await tester.pump();
      expect(find.text('Wajah terdaftar'), findsOneWidget);
      expect(find.text('Daftarkan Ulang Wajah'), findsOneWidget);

      await tester.tap(find.text('Hapus Data Wajah'));
      await tester.pumpAndSettle();
      expect(find.text(faceDeleteConfirmText), findsOneWidget);

      // Batal tidak menghapus apa pun.
      await tester.tap(find.text('Batal'));
      await tester.pumpAndSettle();
      expect(find.text(faceDeleteConfirmText), findsNothing);
    },
  );

  testWidgets(
    'Profil: face service offline menyembunyikan tombol daftar, hapus tetap ada',
    (WidgetTester tester) async {
      await tester.pumpWidget(faceSection(true, online: false));
      await tester.pump();
      expect(find.text(faceServiceOfflineText), findsOneWidget);
      expect(find.text('Daftarkan Ulang Wajah'), findsNothing);
      expect(find.text('Hapus Data Wajah'), findsOneWidget);
    },
  );

  testWidgets('Bottom navigation tiga tab ditampilkan', (
    WidgetTester tester,
  ) async {
    // Di aplikasi, AuthProvider selalu tersedia di atas shell (Dashboard membaca data pengguna darinya).
    await tester.pumpWidget(
      ChangeNotifierProvider<AuthProvider>(
        create: (_) => AuthProvider(),
        child: const MaterialApp(home: MainShellScreen()),
      ),
    );
    await tester.pump(const Duration(seconds: 11));

    expect(find.text('Home'), findsWidgets);
    expect(find.text('Courses'), findsOneWidget);
    expect(find.text('Profile'), findsOneWidget);
  });
}
