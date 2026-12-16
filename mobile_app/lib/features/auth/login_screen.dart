import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../../core/api_client.dart';
import '../../core/widgets/app_text_field.dart';
import '../../core/widgets/primary_button.dart';
import 'widgets/login_illustration.dart';
import '../../core/widgets/status_text.dart';
import '../../core/widgets/secondary_button.dart';
import '../../core/widgets/fade_slide_in.dart';
import '../../core/theme/app_theme.dart';
import '../../providers/auth_provider.dart';
import '../../services/biometric_service.dart';
import '../../core/validators.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final identifierController = TextEditingController();
  final passwordController = TextEditingController();
  bool loading = false;
  bool obscurePassword = true;
  String? errorText;

  final biometric = BiometricService();
  String? biometricIdentifier;
  bool biometricSupported = false;
  // Tombol Face kamera hanya tampil bila face service lokal online (B3 butir 7).
  bool faceServiceAvailable = false;

  @override
  void initState() {
    super.initState();
    _loadBiometric();
  }

  Future<void> _loadBiometric() async {
    biometricIdentifier = await biometric.getLastIdentifier();
    if (biometricIdentifier != null) {
      biometricSupported = await biometric.supportsFace();
    }
    if (!mounted) return;
    faceServiceAvailable = await context.read<AuthProvider>().isFaceServiceAvailable();
    if (mounted) setState(() {});
  }

  Future<void> login() async {
    final invalid = validateLogin(identifierController.text, passwordController.text);
    if (invalid != null) {
      setState(() => errorText = invalid);
      return;
    }
    setState(() { loading = true; errorText = null; });
    try {
      await context.read<AuthProvider>().login(identifierController.text.trim(), passwordController.text);
    } on DioException catch (error) {
      if (error.response?.statusCode == 401) {
        setState(() => errorText = 'NIM/NIP atau password salah.');
      } else {
        setState(() => errorText = ApiClient.mapError(error));
      }
    } catch (_) {
      setState(() => errorText = 'Terjadi kesalahan. Coba lagi.');
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> loginWithFace() async {
    if (biometricIdentifier == null) return;
    setState(() { loading = true; errorText = null; });
    try {
      final authenticated = await biometric.authenticate();
      if (!authenticated) {
        setState(() => errorText = 'Verifikasi wajah dibatalkan. Gunakan password.');
        return;
      }
      final token = await biometric.getToken(biometricIdentifier!);
      if (token == null) {
        setState(() => errorText = 'Kredensial wajah tidak tersedia. Gunakan password.');
        return;
      }
      final deviceId = await biometric.getDeviceId();
      if (!mounted) return;
      await context.read<AuthProvider>().loginWithBiometric(
        biometricIdentifier!,
        deviceId,
        token,
      );
    } on DioException catch (error) {
      if (error.response?.statusCode == 401) {
        await biometric.deleteToken(biometricIdentifier!);
        setState(() => errorText = 'Kredensial wajah tidak berlaku. Gunakan password.');
      } else {
        setState(() => errorText = ApiClient.mapError(error));
      }
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  void dispose() {
    identifierController.dispose();
    passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final showFaceCamera = faceServiceAvailable && identifierController.text.trim().isNotEmpty;
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(AppSpacing.gutter, AppSpacing.s24, AppSpacing.gutter, AppSpacing.s24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Center(child: LoginIllustration(height: 120)),
              const SizedBox(height: AppSpacing.s16),
              FadeSlideIn(
                child: Column(
                  children: [
                    // Wordmark: identitas dengan warna primer.
                    Text('SISDIK', textAlign: TextAlign.center, style: AppText.display.copyWith(letterSpacing: 0.5, color: AppColors.primary)),
                    const SizedBox(height: AppSpacing.s4),
                    Text('Sistem Informasi Akademik', textAlign: TextAlign.center, style: AppText.caption),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.s32),
              FadeSlideIn(
                delay: 0.25,
                // Form masuk dalam kartu putih berbayang lembut di atas latar.
                child: DecoratedBox(
                  decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(AppRadius.xl), boxShadow: AppShadows.raised),
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.s20),
                    child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('Masuk ke akun Anda', style: AppText.heading),
                    const SizedBox(height: AppSpacing.s4),
                    Text('Gunakan NIM (mahasiswa) atau NIP (dosen).', style: AppText.caption),
                    const SizedBox(height: AppSpacing.s20),
                    AppTextField(
                      label: 'NIM / NIP',
                      controller: identifierController,
                      prefixIcon: Icons.badge_rounded,
                      keyboardType: TextInputType.text,
                      monospace: true,
                      onChanged: (_) => setState(() {}),
                    ),
                    const SizedBox(height: AppSpacing.s20),
                    AppTextField(
                      label: 'Password',
                      controller: passwordController,
                      obscureText: obscurePassword,
                      prefixIcon: Icons.lock_rounded,
                      suffixIcon: IconButton(
                        tooltip: obscurePassword ? 'Tampilkan password' : 'Sembunyikan password',
                        icon: Icon(obscurePassword ? Icons.visibility_off_rounded : Icons.visibility_rounded, color: AppColors.inkMuted),
                        onPressed: () => setState(() => obscurePassword = !obscurePassword),
                      ),
                    ),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(onPressed: () => context.push('/forgot-password'), child: const Text('Lupa password?')),
                    ),
                    if (errorText != null) ...[
                      StatusText(text: errorText!, icon: Icons.error_outline_rounded, color: AppColors.danger),
                      const SizedBox(height: AppSpacing.s12),
                    ],
                    PrimaryButton(label: 'Masuk', loading: loading, onPressed: login),
                    if (biometricSupported || showFaceCamera) ...[
                      const SizedBox(height: AppSpacing.s20),
                      Row(children: [
                        const Expanded(child: Divider()),
                        Padding(padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s12), child: Text('atau', style: AppText.caption)),
                        const Expanded(child: Divider()),
                      ]),
                      const SizedBox(height: AppSpacing.s20),
                    ],
                    if (biometricSupported) ...[
                      SecondaryButton(label: 'Masuk dengan Wajah', icon: Icons.face_rounded, onPressed: loading ? null : loginWithFace),
                      const SizedBox(height: AppSpacing.s8),
                    ],
                    if (showFaceCamera)
                      SecondaryButton(
                        label: 'Masuk dengan Wajah',
                        icon: Icons.face_retouching_natural_rounded,
                        onPressed: () => context.push('/face?mode=login&identifier=${Uri.encodeComponent(identifierController.text.trim())}'),
                      ),
                  ],
                ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
