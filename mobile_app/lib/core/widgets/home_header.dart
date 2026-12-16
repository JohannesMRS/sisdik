import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

/// Salam sesuai jam lokal: 04–10 pagi, 11–14 siang, 15–17 sore, selainnya malam.
String greetingFor(DateTime now) {
  final hour = now.hour;
  if (hour >= 4 && hour <= 10) return 'Selamat pagi';
  if (hour >= 11 && hour <= 14) return 'Selamat siang';
  if (hour >= 15 && hour <= 17) return 'Selamat sore';
  return 'Selamat malam';
}

/// Kepala beranda: latar navy polos (tanpa gradasi; nama dipertahankan sesuai spec), sudut bawah 24, teks putih.
class GradientHeader extends StatelessWidget {
  final String greeting;
  final String name;
  final String? subtitle;
  final Widget? trailing;
  final Widget? bottom;

  const GradientHeader({super.key, required this.greeting, required this.name, this.subtitle, this.trailing, this.bottom});

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(
      color: AppColors.primary,
      borderRadius: BorderRadius.vertical(bottom: Radius.circular(AppRadius.xl)),
    ),
    child: SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(AppSpacing.gutter, AppSpacing.s16, AppSpacing.gutter, AppSpacing.s24),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(greeting, style: AppText.label.copyWith(color: AppColors.primarySoft)),
                const SizedBox(height: 2),
                Semantics(
                  header: true,
                  child: Text(name, style: AppText.title.copyWith(color: Colors.white), maxLines: 2, overflow: TextOverflow.ellipsis),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 2),
                  Text(subtitle!, style: AppText.caption.copyWith(color: AppColors.primarySoft)),
                ],
              ]),
            ),
            if (trailing != null) ...[const SizedBox(width: AppSpacing.s12), trailing!],
          ]),
          if (bottom != null) ...[const SizedBox(height: AppSpacing.s16), bottom!],
        ]),
      ),
    ),
  );
}
