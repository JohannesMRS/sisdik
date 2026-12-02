import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../core/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/list_group.dart';
import '../../core/widgets/confirm_dialog.dart';
import '../../core/widgets/secondary_button.dart';
import '../../core/widgets/section_header.dart';
import '../../services/admin_service.dart';

/// Bagian "Akun" di detail mahasiswa/dosen: Edit, Reset password, Nonaktifkan/Aktifkan.
class AccountActions extends StatelessWidget {
  final String userId;
  final String name;
  final String identifierLabel; // 'NIM' atau 'NIP'
  final bool isActive;
  final String editLocation;
  final AdminService service;
  final Future<void> Function() onChanged;

  const AccountActions({
    super.key,
    required this.userId,
    required this.name,
    required this.identifierLabel,
    required this.isActive,
    required this.editLocation,
    required this.service,
    required this.onChanged,
  });

  void _message(BuildContext context, String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  Future<void> _resetPassword(BuildContext context) async {
    final confirmed = await ConfirmDialog.show(
      context,
      title: 'Reset password',
      content: 'Password $name akan dikembalikan ke $identifierLabel dan wajib diganti saat login berikutnya. Sesi aktif ikut diakhiri.',
      actionLabel: 'Reset',
      destructive: true,
    );
    if (!confirmed || !context.mounted) return;
    try {
      await service.resetPassword(userId);
      if (context.mounted) _message(context, 'Password direset ke $identifierLabel.');
    } on DioException catch (e) {
      if (context.mounted) _message(context, ApiClient.mapError(e));
    }
  }

  Future<void> _toggleActive(BuildContext context) async {
    if (isActive) {
      final confirmed = await ConfirmDialog.show(
        context,
        title: 'Nonaktifkan akun',
        content: '$name tidak bisa login lagi dan semua sesi, biometric, serta data wajahnya dicabut. Riwayat tugas tetap tersimpan.',
        actionLabel: 'Nonaktifkan',
        destructive: true,
      );
      if (!confirmed || !context.mounted) return;
    }
    try {
      await service.setActive(userId, !isActive);
      if (context.mounted) _message(context, isActive ? 'Akun dinonaktifkan.' : 'Akun diaktifkan kembali.');
      await onChanged();
    } on DioException catch (e) {
      if (context.mounted) _message(context, ApiClient.mapError(e));
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const SectionHeader(title: 'Akun'),
      // Aksi biasa sebagai baris menu; aksi destruktif dipisah di bawahnya.
      ListGroup(
        children: [
          ListRow(
            leading: const Icon(Icons.edit_outlined),
            title: Text('Edit data', style: AppText.bodyMedium),
            onTap: () async {
              await context.push(editLocation);
              await onChanged();
            },
          ),
          ListRow(
            leading: const Icon(Icons.lock_reset_rounded),
            title: Text('Reset password', style: AppText.bodyMedium),
            onTap: () => _resetPassword(context),
          ),
        ],
      ),
      const SizedBox(height: AppSpacing.s24),
      SecondaryButton(
        label: isActive ? 'Nonaktifkan akun' : 'Aktifkan akun',
        icon: isActive ? Icons.block_rounded : Icons.check_circle_rounded,
        destructive: isActive,
        onPressed: () => _toggleActive(context),
      ),
    ],
  );
}
