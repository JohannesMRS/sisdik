import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

/// Dialog konfirmasi: tanpa ikon dekoratif; "Batal" sebagai tombol teks,
/// aksi utama sebagai tombol terisi (`danger` bila destruktif). Mengembalikan true bila dikonfirmasi.
class ConfirmDialog {
  static Future<bool> show(BuildContext context, {required String title, required String content, required String actionLabel, bool destructive = false}) async {
    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(content),
        actionsPadding: const EdgeInsets.fromLTRB(AppSpacing.s16, 0, AppSpacing.s16, AppSpacing.s16),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            style: TextButton.styleFrom(foregroundColor: AppColors.inkMuted),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(
              minimumSize: const Size(64, 48),
              backgroundColor: destructive ? AppColors.danger : AppColors.navy,
              foregroundColor: Colors.white,
            ),
            child: Text(actionLabel),
          ),
        ],
      ),
    );
    return result ?? false;
  }
}
