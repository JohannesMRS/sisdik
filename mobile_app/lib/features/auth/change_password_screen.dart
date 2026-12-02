import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/api_client.dart';
import '../../core/widgets/app_text_field.dart';
import '../../core/widgets/primary_button.dart';
import '../../core/widgets/status_text.dart';
import '../../core/theme/app_theme.dart';
import '../../providers/auth_provider.dart';
import '../../core/validators.dart';

class ChangePasswordScreen extends StatefulWidget {
  const ChangePasswordScreen({super.key});

  @override
  State<ChangePasswordScreen> createState() => _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends State<ChangePasswordScreen> {
  final currentController = TextEditingController();
  final newController = TextEditingController();
  final confirmController = TextEditingController();
  bool loading = false;
  bool showCurrent = false;
  bool showNew = false;
  bool showConfirm = false;
  String? errorText;

  PasswordRules get rules => PasswordRules.check(
        newController.text,
        currentPassword: currentController.text,
        identifier: context.read<AuthProvider>().user?['identifier']?.toString(),
      );

  Future<void> submit() async {
    if (!rules.allMet) {
      setState(() => errorText = 'Password baru belum memenuhi semua aturan.');
      return;
    }
    if (newController.text != confirmController.text) {
      setState(() => errorText = 'Konfirmasi password tidak sama.');
      return;
    }
    setState(() { loading = true; errorText = null; });
    try {
      await context.read<AuthProvider>().changePassword(currentController.text, newController.text, confirmController.text);
    } on DioException catch (error) {
      setState(() => errorText = ApiClient.mapError(error));
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Widget _rule(bool met, String text) => Padding(
    padding: const EdgeInsets.only(bottom: AppSpacing.s8),
    child: Row(children: [
      Icon(met ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded, size: 20, color: met ? AppColors.success : AppColors.inkMuted),
      const SizedBox(width: AppSpacing.s8),
      Expanded(child: Text(text, style: AppText.label.copyWith(color: met ? AppColors.ink : AppColors.inkMuted, fontWeight: FontWeight.w400))),
    ]),
  );

  Widget _visibility(bool visible, VoidCallback onTap) => IconButton(
    tooltip: visible ? 'Sembunyikan password' : 'Tampilkan password',
    icon: Icon(visible ? Icons.visibility_rounded : Icons.visibility_off_rounded, color: AppColors.inkMuted),
    onPressed: onTap,
  );

  @override
  Widget build(BuildContext context) {
    final rules = this.rules;
    return Scaffold(
      appBar: AppBar(title: const Text('Ganti Password'), automaticallyImplyLeading: Navigator.of(context).canPop()),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.gutter),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            // Pemberitahuan sebagai baris berlatar navy muda, tanpa kartu bergaris.
            Container(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s16, vertical: AppSpacing.s12),
              decoration: BoxDecoration(color: AppColors.navySoft, borderRadius: BorderRadius.circular(AppRadius.md)),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Icon(Icons.shield_outlined, color: AppColors.navy, size: 20),
                const SizedBox(width: AppSpacing.s12),
                Expanded(child: Text('Demi keamanan, ganti password awal sebelum melanjutkan.', style: AppText.label.copyWith(fontWeight: FontWeight.w400))),
              ]),
            ),
            const SizedBox(height: AppSpacing.s24),
            AppTextField(label: 'Password lama', controller: currentController, obscureText: !showCurrent, prefixIcon: Icons.lock_outline_rounded, onChanged: (_) => setState(() {}), suffixIcon: _visibility(showCurrent, () => setState(() => showCurrent = !showCurrent))),
            const SizedBox(height: AppSpacing.s20),
            AppTextField(label: 'Password baru', controller: newController, obscureText: !showNew, prefixIcon: Icons.lock_rounded, onChanged: (_) => setState(() {}), suffixIcon: _visibility(showNew, () => setState(() => showNew = !showNew))),
            const SizedBox(height: AppSpacing.s20),
            AppTextField(label: 'Konfirmasi password baru', controller: confirmController, obscureText: !showConfirm, prefixIcon: Icons.lock_rounded, onChanged: (_) => setState(() {}), suffixIcon: _visibility(showConfirm, () => setState(() => showConfirm = !showConfirm))),
            const SizedBox(height: AppSpacing.s24),
            Text('Aturan password', style: AppText.bodyStrong),
            const SizedBox(height: AppSpacing.s12),
            _rule(rules.minLength, 'Min 8 karakter'),
            _rule(rules.hasLetterAndNumber, 'Huruf dan angka'),
            _rule(rules.differsFromCurrent, 'Tidak boleh sama dengan password lama'),
            _rule(rules.differsFromIdentifier, 'Tidak boleh sama dengan NIM/NIP'),
            _rule(rules.maxLength, 'Maksimal 72 karakter'),
            if (errorText != null) ...[
              const SizedBox(height: AppSpacing.s8),
              StatusText(text: errorText!, icon: Icons.error_outline_rounded, color: AppColors.danger),
            ],
            const SizedBox(height: AppSpacing.s24),
            PrimaryButton(label: 'Simpan Password', loading: loading, onPressed: submit),
          ]),
        ),
      ),
    );
  }
}
