import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

/// Tombol sekunder bergaris; `destructive` untuk aksi berbahaya (hapus, keluar).
/// Label boleh dua baris agar teks panjang tidak terpotong di layar sempit.
class SecondaryButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool destructive;

  const SecondaryButton({super.key, required this.label, this.onPressed, this.icon, this.destructive = false});

  @override
  Widget build(BuildContext context) {
    final color = destructive ? AppColors.danger : AppColors.ink;
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 52, minWidth: double.infinity),
      child: OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          foregroundColor: color,
          disabledForegroundColor: AppColors.inkDisabled,
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s16, vertical: AppSpacing.s12),
          backgroundColor: AppColors.surface,
          side: BorderSide(color: onPressed == null ? AppColors.hairline : (destructive ? AppColors.danger : AppColors.outline)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (icon != null) ...[Icon(icon, size: 20), const SizedBox(width: AppSpacing.s8)],
            Flexible(child: Text(label, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis)),
          ],
        ),
      ),
    );
  }
}
