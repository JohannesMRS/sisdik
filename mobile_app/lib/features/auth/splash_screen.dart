import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/fade_slide_in.dart';

class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(
      child: FadeSlideIn(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(color: AppColors.primary, borderRadius: BorderRadius.circular(20)),
            child: const Icon(Icons.school_rounded, color: Colors.white, size: 40),
          ),
          const SizedBox(height: AppSpacing.lg),
          Text('SISDIK', style: AppText.pageHeading.copyWith(color: AppColors.primary, fontSize: 28, letterSpacing: 1)),
          const SizedBox(height: AppSpacing.xs),
          Text('Sistem Informasi Akademik', style: AppText.support),
          const SizedBox(height: AppSpacing.xl),
          const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2.5)),
        ]),
      ),
    ),
  );
}
