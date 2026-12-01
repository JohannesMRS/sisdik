import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

/// Pasangan label kecil + nilai, untuk informasi akademik (NIM, Prodi, IPK, NIP).
class InfoTile extends StatelessWidget {
  final String label;
  final String value;
  final IconData? icon;

  const InfoTile({super.key, required this.label, required this.value, this.icon});

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      if (icon != null) ...[
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(color: AppColors.primaryLight, borderRadius: BorderRadius.circular(10)),
          child: Icon(icon, size: 20, color: AppColors.primary),
        ),
        const SizedBox(width: AppSpacing.md),
      ],
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: AppText.support),
            const SizedBox(height: 2),
            Text(value, style: AppText.bodyMedium),
          ],
        ),
      ),
    ],
  );
}
