import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

/// Judul bagian dengan aksi opsional di kanan (mis. "Lihat semua"); target sentuh aksi ≥ 48.
class SectionHeader extends StatelessWidget {
  final String title;
  final String? actionLabel;
  final VoidCallback? onAction;

  const SectionHeader({super.key, required this.title, this.actionLabel, this.onAction});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: AppSpacing.s12),
    child: Row(
      children: [
        Expanded(child: Semantics(header: true, child: Text(title, style: AppText.heading))),
        if (actionLabel != null)
          TextButton(
            onPressed: onAction,
            style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s12), minimumSize: const Size(48, 48)),
            child: Text(actionLabel!),
          ),
      ],
    ),
  );
}
