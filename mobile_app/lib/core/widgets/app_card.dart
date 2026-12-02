import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

/// Blok tunggal: radius 12, garis netral tipis, tanpa bayangan (DESIGN_SYSTEM.md §6.3).
/// Untuk daftar item sejenis pakai `ListGroup`, bukan satu AppCard per item.
class AppCard extends StatelessWidget {
  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;
  final Color? color;

  const AppCard({super.key, required this.child, this.onTap, this.padding = const EdgeInsets.all(AppSpacing.s16), this.color});

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(AppRadius.lg);
    return Container(
      decoration: BoxDecoration(
        color: color ?? AppColors.surface,
        borderRadius: radius,
        border: Border.all(color: AppColors.hairline),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: radius,
        child: InkWell(
          borderRadius: radius,
          onTap: onTap,
          splashColor: Colors.transparent,
          highlightColor: AppColors.surfaceSunken,
          child: Padding(padding: padding, child: child),
        ),
      ),
    );
  }
}
