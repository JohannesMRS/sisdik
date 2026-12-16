import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

/// Tunda masuk item daftar ke-[index]: 40 ms per item, maksimal 8 item (sebagai pecahan `AppMotion.pageEnter`).
double staggerDelay(int index) => (index.clamp(0, 8) * 40) / AppMotion.pageEnter.inMilliseconds;

/// Muncul halus: fade + naik 8 px. `delay` (0–1) menunda dalam durasi total agar bisa bertahap.
/// Bila pengguna meminta gerak dikurangi, anak langsung tampil tanpa animasi.
class FadeSlideIn extends StatelessWidget {
  final Widget child;
  final double delay;
  final Duration duration;

  const FadeSlideIn({super.key, required this.child, this.delay = 0, this.duration = AppMotion.pageEnter});

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: duration,
      curve: Interval(delay.clamp(0, 0.9), 1, curve: Curves.easeOutCubic),
      builder: (context, value, child) => Opacity(
        opacity: value,
        child: Transform.translate(offset: Offset(0, 8 * (1 - value)), child: child),
      ),
      child: child,
    );
  }
}
