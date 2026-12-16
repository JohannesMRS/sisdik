import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import 'tonal_icon.dart';

/// Kartu untuk sekelompok baris sejenis (Soft UI: putih, radius 16, bayangan lembut, tanpa garis tepi),
/// baris dipisah garis tipis.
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
        boxShadow: AppShadows.card,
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

  /// Warna wadah bila [leading] berupa [Icon] (otomatis dibungkus [TonalIcon]).
  final Tone? leadingTone;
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
    this.leadingTone,
    this.subtitle,
    this.trailing,
    this.onTap,
    this.showChevron = true,
    this.padding = _defaultPadding,
    this.crossAxisAlignment = CrossAxisAlignment.center,
  });

  static const _defaultPadding = EdgeInsets.symmetric(horizontal: AppSpacing.s16, vertical: 14);

  bool get tonal => leading is Icon && (leading as Icon).icon != null;

  @override
  Widget build(BuildContext context) {
    final trailingWidget = trailing ??
        (onTap != null && showChevron
            ? const Icon(Icons.chevron_right_rounded, color: AppColors.inkMuted, size: 20)
            : null);
    return InkWell(
      onTap: onTap,
      splashColor: AppColors.primarySoft,
      highlightColor: AppColors.muted.withValues(alpha: 0.6),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 56),
        child: Padding(
          // Ikon tonal 40 + padding vertikal 8 = tinggi 56, sama dengan baris tanpa ikon.
          padding: tonal && padding == _defaultPadding ? const EdgeInsets.symmetric(horizontal: AppSpacing.s16, vertical: 8) : padding,
          child: Row(
            crossAxisAlignment: crossAxisAlignment,
            children: [
              if (leading != null) ...[
                if (tonal)
                  TonalIcon(icon: (leading as Icon).icon!, tone: leadingTone ?? Tone.primary)
                else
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
