import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import 'secondary_button.dart';

/// Keadaan galat: susunan sama dengan EmptyState, ikon berwarna `danger`, tombol "Coba lagi".
class ErrorState extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const ErrorState({super.key, required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(AppSpacing.s24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 280),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const ExcludeSemantics(child: Icon(Icons.error_outline_rounded, size: 32, color: AppColors.danger)),
            const SizedBox(height: AppSpacing.s12),
            Text(message, textAlign: TextAlign.center, style: AppText.body),
            const SizedBox(height: AppSpacing.s16),
            SizedBox(width: 200, child: SecondaryButton(label: 'Coba lagi', icon: Icons.refresh_rounded, onPressed: onRetry)),
          ],
        ),
      ),
    ),
  );
}
