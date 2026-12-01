import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

class ConfirmDialog {
  static Future<bool> show(BuildContext context, {required String title, required String content, required String actionLabel, bool destructive = false}) async {
    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        icon: Icon(
          destructive ? Icons.warning_amber_rounded : Icons.help_outline_rounded,
          color: destructive ? AppColors.error : AppColors.primary,
        ),
        title: Text(title),
        content: Text(content),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            style: TextButton.styleFrom(foregroundColor: AppColors.textSecondary),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: destructive ? AppColors.error : AppColors.primary),
            child: Text(actionLabel),
          ),
        ],
      ),
    );
    return result ?? false;
  }
}
