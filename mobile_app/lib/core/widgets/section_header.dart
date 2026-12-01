import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

/// Judul bagian dengan aksi opsional di kanan (mis. "Lihat semua").
class SectionHeader extends StatelessWidget {
  final String title;
  final String? actionLabel;
  final VoidCallback? onAction;

  const SectionHeader({super.key, required this.title, this.actionLabel, this.onAction});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: AppSpacing.md),
    child: Row(
      children: [
        Expanded(child: Text(title, style: AppText.sectionHeading)),
        if (actionLabel != null)
          TextButton(
            onPressed: onAction,
            style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm), minimumSize: const Size(48, 40)),
            child: Text(actionLabel!),
          ),
      ],
    ),
  );
}
