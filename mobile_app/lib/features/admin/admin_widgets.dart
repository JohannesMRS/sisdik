import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_card.dart';

/// Kartu menu admin: ikon dalam kotak biru muda, judul, keterangan opsional, dan panah.
class AdminMenuCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback onTap;

  const AdminMenuCard({super.key, required this.icon, required this.title, required this.onTap, this.subtitle});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
    child: AppCard(
      onTap: onTap,
      child: Row(children: [
        AdminIconBox(icon: icon),
        const SizedBox(width: AppSpacing.md),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: AppText.bodyMedium),
          if (subtitle != null) Text(subtitle!, style: AppText.support),
        ])),
        const Icon(Icons.chevron_right_rounded, color: AppColors.textSecondary),
      ]),
    ),
  );
}

/// Ikon dalam kotak bersudut membulat berwarna biru muda.
class AdminIconBox extends StatelessWidget {
  final IconData icon;
  const AdminIconBox({super.key, required this.icon});

  @override
  Widget build(BuildContext context) => Container(
    width: 40,
    height: 40,
    decoration: BoxDecoration(color: AppColors.primaryLight, borderRadius: BorderRadius.circular(AppRadius.button)),
    child: Icon(icon, color: AppColors.primary, size: 22),
  );
}

/// Teks pesan galat di bawah form (mis. pesan 409 dari server).
class FormErrorText extends StatelessWidget {
  final String? message;
  const FormErrorText({super.key, this.message});

  @override
  Widget build(BuildContext context) => message == null
      ? const SizedBox.shrink()
      : Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.md),
          child: Text(message!, style: AppText.support.copyWith(color: AppColors.error)),
        );
}
