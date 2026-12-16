import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import 'tonal_icon.dart';

/// Ubin ringkasan angka (beranda): ikon tonal, angka mono, label. Dibaca pembaca layar sebagai "label nilai".
class StatTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Tone tone;
  final VoidCallback? onTap;

  const StatTile({super.key, required this.icon, required this.label, required this.value, this.tone = Tone.primary, this.onTap});

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(AppRadius.lg);
    return Semantics(
      label: '$label $value',
      button: onTap != null,
      excludeSemantics: true,
      child: DecoratedBox(
        decoration: BoxDecoration(color: AppColors.surface, borderRadius: radius, boxShadow: AppShadows.card),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: radius,
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.s12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                TonalIcon(icon: icon, tone: tone, size: 32),
                const SizedBox(height: AppSpacing.s8),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(value, style: AppText.statValue, maxLines: 1),
                ),
                Text(label, style: AppText.caption, maxLines: 2, overflow: TextOverflow.ellipsis),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
