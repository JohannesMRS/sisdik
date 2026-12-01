import 'package:flutter/material.dart';
import 'package:shimmer/shimmer.dart';
import '../theme/app_theme.dart';

class SkeletonBox extends StatelessWidget {
  final double width;
  final double height;
  final double radius;

  const SkeletonBox({super.key, required this.width, required this.height, this.radius = 8});

  @override
  Widget build(BuildContext context) => Shimmer.fromColors(
    baseColor: AppColors.border,
    highlightColor: AppColors.background,
    child: Container(width: width, height: height, decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(radius))),
  );
}

class SkeletonCard extends StatelessWidget {
  const SkeletonCard({super.key});

  @override
  Widget build(BuildContext context) => const Card(child: Padding(padding: EdgeInsets.all(AppSpacing.lg), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    SkeletonBox(width: 120, height: 12),
    SizedBox(height: AppSpacing.md),
    SkeletonBox(width: double.infinity, height: 18),
    SizedBox(height: AppSpacing.sm),
    SkeletonBox(width: 180, height: 12),
  ])));
}
