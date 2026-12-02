import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

/// Satu permukaan untuk sekelompok baris sejenis, dipisah garis tipis (DESIGN_SYSTEM.md §6.3).
/// Pengganti "satu kartu per item".
class ListGroup extends StatelessWidget {
  final List<Widget> children;

  /// Jarak kiri garis pemisah; 0 untuk garis penuh.
  final double dividerIndent;

  const ListGroup({super.key, required this.children, this.dividerIndent = AppSpacing.s16});

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(AppRadius.lg);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: radius,
        border: Border.all(color: AppColors.hairline),
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: Material(
          type: MaterialType.transparency,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (index, child) in children.indexed) ...[
                if (index > 0) Divider(height: 1, indent: dividerIndent),
                child,
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Baris di dalam [ListGroup]: tinggi minimum 56, umpan balik tekan berupa latar `surfaceSunken`.
class ListRow extends StatelessWidget {
  final Widget? leading;
  final Widget title;
  final Widget? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;

  /// Tampilkan chevron bila baris bisa ditekan dan [trailing] kosong.
  final bool showChevron;
  final EdgeInsetsGeometry padding;
  final CrossAxisAlignment crossAxisAlignment;

  const ListRow({
    super.key,
    required this.title,
    this.leading,
    this.subtitle,
    this.trailing,
    this.onTap,
    this.showChevron = true,
    this.padding = const EdgeInsets.symmetric(horizontal: AppSpacing.s16, vertical: 14),
    this.crossAxisAlignment = CrossAxisAlignment.center,
  });

  @override
  Widget build(BuildContext context) {
    final trailingWidget = trailing ??
        (onTap != null && showChevron
            ? const Icon(Icons.chevron_right_rounded, color: AppColors.inkMuted, size: 20)
            : null);
    return InkWell(
      onTap: onTap,
      splashColor: Colors.transparent,
      highlightColor: AppColors.surfaceSunken,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 56),
        child: Padding(
          padding: padding,
          child: Row(
            crossAxisAlignment: crossAxisAlignment,
            children: [
              if (leading != null) ...[
                IconTheme.merge(data: const IconThemeData(color: AppColors.inkMuted, size: 20), child: leading!),
                const SizedBox(width: AppSpacing.s12),
              ],
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    DefaultTextStyle.merge(style: AppText.bodyStrong, child: title),
                    if (subtitle != null) ...[
                      const SizedBox(height: 2),
                      DefaultTextStyle.merge(style: AppText.caption, child: subtitle!),
                    ],
                  ],
                ),
              ),
              if (trailingWidget != null) ...[
                const SizedBox(width: AppSpacing.s12),
                trailingWidget,
              ],
            ],
          ),
        ),
      ),
    );
  }
}
