import 'package:flutter/material.dart';
import 'package:shimmer/shimmer.dart';
import '../theme/app_theme.dart';

/// Blok placeholder; shimmer pelan dan berhenti bila pengguna meminta gerak dikurangi.
class SkeletonBox extends StatelessWidget {
  final double width;
  final double height;
  final double radius;

  const SkeletonBox({super.key, required this.width, required this.height, this.radius = AppRadius.sm});

  @override
  Widget build(BuildContext context) {
    final block = Container(
      width: width,
      height: height,
      decoration: BoxDecoration(color: AppColors.surfaceSunken, borderRadius: BorderRadius.circular(radius)),
    );
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) return block;
    return Shimmer.fromColors(
      baseColor: AppColors.surfaceSunken,
      highlightColor: AppColors.paper,
      period: const Duration(milliseconds: 1200),
      child: block,
    );
  }
}

/// Placeholder berbentuk baris list (kolom kiri + tiga baris teks), di dalam permukaan bergaris tipis.
class SkeletonCard extends StatelessWidget {
  const SkeletonCard({super.key});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s16, vertical: 14),
    decoration: BoxDecoration(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(AppRadius.lg),
      border: Border.all(color: AppColors.hairline),
    ),
    child: const Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      SkeletonBox(width: 40, height: 48),
      SizedBox(width: AppSpacing.s12),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SkeletonBox(width: 120, height: 12),
          SizedBox(height: AppSpacing.s8),
          SkeletonBox(width: double.infinity, height: 16),
          SizedBox(height: AppSpacing.s8),
          SkeletonBox(width: 160, height: 12),
        ]),
      ),
    ]),
  );
}
