import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../core/api_client.dart';
import '../../core/widgets/app_text_field.dart';
import '../../core/widgets/primary_button.dart';
import '../../core/widgets/fade_slide_in.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/theme/app_theme.dart';
import '../../core/validators.dart';

class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final identifierController = TextEditingController();
  bool loading = false;
  bool success = false;
  String? errorText;

  Future<void> submit() async {
    final invalid = validateIdentifier(identifierController.text);
    if (invalid != null) {
      setState(() => errorText = invalid);
      return;
    }
    setState(() { loading = true; errorText = null; });
    try {
      await ApiClient.dio.post('/auth/forgot-password', data: {'identifier': identifierController.text.trim()});
      setState(() => success = true);
    } on DioException catch (error) {
      setState(() => errorText = ApiClient.mapError(error));
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Lupa Password')),
    body: SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: success
            ? FadeSlideIn(
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  const SizedBox(height: AppSpacing.xxl),
                  const EmptyState(
                    icon: Icons.mark_email_read_rounded,
                    title: 'Permintaan tercatat',
                    description: 'Jika NIM/NIP terdaftar, permintaan reset sudah dicatat. Hubungi pengelola untuk menerima password sementara.',
                  ),
                  const SizedBox(height: AppSpacing.xl),
                  PrimaryButton(label: 'Kembali ke Login', onPressed: () => context.go('/login')),
                ]),
              )
            : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(color: AppColors.primaryLight, borderRadius: BorderRadius.circular(AppRadius.card)),
                  child: const Icon(Icons.key_rounded, color: AppColors.primary, size: 28),
                ),
                const SizedBox(height: AppSpacing.lg),
                Text('Reset password', style: AppText.pageHeading),
                const SizedBox(height: AppSpacing.sm),
                Text('Masukkan NIM/NIP. Permintaan akan diteruskan, lalu kamu akan menerima password sementara.', style: AppText.body.copyWith(color: AppColors.textSecondary)),
                const SizedBox(height: AppSpacing.xl),
                AppTextField(label: 'NIM / NIP', controller: identifierController, errorText: errorText, prefixIcon: Icons.badge_rounded),
                const SizedBox(height: AppSpacing.xl),
                PrimaryButton(label: 'Kirim Permintaan', loading: loading, onPressed: submit),
              ]),
      ),
    ),
  );
}
