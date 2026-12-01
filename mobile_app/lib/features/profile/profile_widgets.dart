import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/formatters.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/profile_avatar.dart';
import '../../providers/auth_provider.dart';
import 'profile_photo_sheet.dart';

/// Kepala Profil: foto 96 + tombol ganti foto + nama + peran.
class ProfileHeader extends StatelessWidget {
  final String? name;
  final String roleLabel;

  const ProfileHeader({super.key, required this.name, required this.roleLabel});

  @override
  Widget build(BuildContext context) {
    final photo = context.watch<AuthProvider>().photoBytes;
    return Column(children: [
      Stack(clipBehavior: Clip.none, children: [
        Container(
          padding: const EdgeInsets.all(3),
          decoration: const BoxDecoration(shape: BoxShape.circle, color: AppColors.surface, boxShadow: subtleShadow),
          child: ProfileAvatar(name: name, photo: photo, size: 96),
        ),
        Positioned(
          right: -2,
          bottom: -2,
          child: Material(
            color: AppColors.primary,
            shape: const CircleBorder(side: BorderSide(color: AppColors.surface, width: 3)),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: () => ProfilePhotoSheet.show(context),
              child: const Padding(padding: EdgeInsets.all(8), child: Icon(Icons.photo_camera_rounded, size: 18, color: Colors.white)),
            ),
          ),
        ),
      ]),
      TextButton(onPressed: () => ProfilePhotoSheet.show(context), child: const Text('Ganti foto')),
      Text(name ?? '-', textAlign: TextAlign.center, style: AppText.pageHeading),
      const SizedBox(height: AppSpacing.xs),
      Text(roleLabel, style: AppText.support),
    ]);
  }
}

/// Baris menu di dalam kartu pengaturan.
class ProfileMenuTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback? onTap;
  final Widget? trailing;
  final bool destructive;

  const ProfileMenuTile({super.key, required this.icon, required this.title, this.subtitle, this.onTap, this.trailing, this.destructive = false});

  @override
  Widget build(BuildContext context) {
    final color = destructive ? AppColors.error : AppColors.textPrimary;
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: 2),
      leading: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          color: destructive ? AppColors.error.withValues(alpha: 0.1) : AppColors.primaryLight,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(icon, size: 20, color: destructive ? AppColors.error : AppColors.primary),
      ),
      title: Text(title, style: AppText.bodyMedium.copyWith(color: color)),
      subtitle: subtitle == null ? null : Text(subtitle!, style: AppText.support),
      trailing: trailing ?? (onTap == null ? null : const Icon(Icons.chevron_right_rounded, color: AppColors.textSecondary)),
      onTap: onTap,
    );
  }
}

/// Riwayat perubahan password sebagai daftar ringkas.
class PasswordHistoryCard extends StatelessWidget {
  final List<dynamic> histories;

  const PasswordHistoryCard({super.key, required this.histories});

  @override
  Widget build(BuildContext context) => AppCard(
    child: histories.isEmpty
        ? Text('Belum ada riwayat perubahan password.', style: AppText.body.copyWith(color: AppColors.textSecondary))
        : Column(children: [
            for (final (index, item) in histories.indexed) ...[
              if (index > 0) const Divider(height: AppSpacing.xl),
              Row(children: [
                const Icon(Icons.history_rounded, size: 20, color: AppColors.textSecondary),
                const SizedBox(width: AppSpacing.md),
                Expanded(child: Text(passwordChangeLabel(item['type']), style: AppText.bodyMedium)),
                Text(formatDateTime(parseDeadline(item['changedAt'])), style: AppText.support),
              ]),
            ],
          ]),
  );
}
