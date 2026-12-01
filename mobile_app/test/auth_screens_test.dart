import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_app/core/theme/app_theme.dart';
import 'package:mobile_app/features/auth/change_password_screen.dart';
import 'package:mobile_app/features/auth/login_screen.dart';
import 'package:mobile_app/features/auth/widgets/login_illustration.dart';
import 'package:mobile_app/providers/auth_provider.dart';
import 'package:provider/provider.dart';

Widget app(Widget home, {AuthProvider? auth, double textScale = 1}) => ChangeNotifierProvider<AuthProvider>.value(
  value: auth ?? AuthProvider(),
  child: MaterialApp(
    theme: AppTheme.light,
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(textScale)),
      child: child!,
    ),
    home: home,
  ),
);

void main() {
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  testWidgets('Login menampilkan ilustrasi, identitas, form, dan lupa password', (tester) async {
    await tester.pumpWidget(app(const LoginScreen()));
    await tester.pump(const Duration(milliseconds: 800));
    expect(find.byType(LoginIllustration), findsOneWidget);
    expect(find.text('SISDIK'), findsOneWidget);
    expect(find.text('Sistem Informasi Akademik'), findsOneWidget);
    expect(find.text('Masuk'), findsOneWidget);
    expect(find.text('Lupa password?'), findsOneWidget);
  });

  testWidgets('Login tidak overflow di layar 360x640 dengan teks 1.3x', (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(app(const LoginScreen(), textScale: 1.3));
    await tester.pump(const Duration(milliseconds: 800));
    expect(tester.takeException(), isNull);
  });

  testWidgets('Ilustrasi login beranimasi berhenti dengan rapi saat dibuang', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: Center(child: LoginIllustration())));
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpWidget(const SizedBox());
    expect(tester.takeException(), isNull);
  });

  testWidgets('Ganti password: aturan terpenuhi berikon centang', (tester) async {
    final auth = AuthProvider()..user = {'identifier': '2301001a'};
    await tester.pumpWidget(app(const ChangePasswordScreen(), auth: auth));
    // Kolom kosong: hanya aturan "Maksimal 72 karakter" yang sudah terpenuhi.
    expect(find.byIcon(Icons.check_circle_rounded), findsOneWidget);
    await tester.enterText(find.byType(TextField).at(0), 'Lama12345');
    await tester.enterText(find.byType(TextField).at(1), 'Baru12345');
    await tester.pump();
    expect(find.byIcon(Icons.check_circle_rounded), findsNWidgets(5));
  });
}
