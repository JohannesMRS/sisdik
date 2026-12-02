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
          // Wordmark saja, tanpa kotak ikon bergaya template.
          Text('SISDIK', style: AppText.display.copyWith(fontSize: 34, height: 40 / 34, letterSpacing: 0.5)),
          const SizedBox(height: AppSpacing.s4),
          Text('Sistem Informasi Akademik', style: AppText.caption),
          const SizedBox(height: AppSpacing.s24),
          SizedBox(
            width: 96,
            child: ClipRRect(borderRadius: BorderRadius.circular(1), child: const LinearProgressIndicator(minHeight: 2)),
          ),
        ]),
      ),
    ),
  );
}
