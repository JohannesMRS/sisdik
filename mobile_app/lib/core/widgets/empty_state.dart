import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import 'tonal_icon.dart';

/// Keadaan kosong: ikon tonal besar, judul, dan deskripsi di tengah.
class EmptyState extends StatelessWidget {
  final String title;
  final String description;
  final IconData icon;

  const EmptyState({super.key, required this.title, required this.description, this.icon = Icons.inbox_rounded});

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(AppSpacing.s24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 280),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TonalIcon(icon: icon, size: 64),
            const SizedBox(height: AppSpacing.s16),
            Text(title, textAlign: TextAlign.center, style: AppText.bodyStrong),
            if (description.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.s4),
              Text(description, textAlign: TextAlign.center, style: AppText.body.copyWith(color: AppColors.inkMuted)),
            ],
          ],
        ),
      ),
    ),
  );
}
