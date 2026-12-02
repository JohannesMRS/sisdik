import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

/// Keadaan kosong: ikon outline polos tanpa lingkaran berwarna (DESIGN_SYSTEM.md §6.12).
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
            ExcludeSemantics(child: Icon(icon, size: 32, color: AppColors.inkMuted)),
            const SizedBox(height: AppSpacing.s12),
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
