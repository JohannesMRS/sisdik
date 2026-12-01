import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import 'secondary_button.dart';

class ErrorState extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const ErrorState({super.key, required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(AppSpacing.xl),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(color: AppColors.error.withValues(alpha: 0.1), shape: BoxShape.circle),
            child: const Icon(Icons.error_outline_rounded, size: 36, color: AppColors.error),
          ),
          const SizedBox(height: AppSpacing.lg),
          Text(message, textAlign: TextAlign.center, style: AppText.body),
          const SizedBox(height: AppSpacing.lg),
          SizedBox(width: 200, child: SecondaryButton(label: 'Coba lagi', icon: Icons.refresh_rounded, onPressed: onRetry)),
        ],
      ),
    ),
  );
}
