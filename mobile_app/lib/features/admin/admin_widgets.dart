import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/list_group.dart';
import '../../core/widgets/status_text.dart';

/// Baris menu admin: ikon polos, judul, keterangan opsional, dan chevron.
/// Ditempatkan di dalam `ListGroup` (bukan satu kartu per menu).
class AdminMenuCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback onTap;

  const AdminMenuCard({super.key, required this.icon, required this.title, required this.onTap, this.subtitle});

  @override
  Widget build(BuildContext context) => ListRow(
    leading: Icon(icon),
    title: Text(title, style: AppText.bodyMedium),
    subtitle: subtitle == null ? null : Text(subtitle!),
    onTap: onTap,
  );
}

/// Pesan galat di bawah form (mis. pesan 409 dari server): ikon + teks agar tidak hanya dibedakan warna.
class FormErrorText extends StatelessWidget {
  final String? message;
  const FormErrorText({super.key, this.message});

  @override
  Widget build(BuildContext context) => message == null
      ? const SizedBox.shrink()
      : Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.s12),
          child: StatusText(text: message!, icon: Icons.error_outline_rounded, color: AppColors.danger),
        );
}
