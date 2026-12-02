import 'dart:math' as math;

import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';

/// Ilustrasi login (pilihan B): buku terbuka dengan halaman berbalik, toga melayang, dan titik berkelip.
/// Digambar sendiri dengan palet Design System v2 (navy + aksen amber); satu AnimationController 3 detik berulang.
/// Bila pengguna meminta gerak dikurangi, ilustrasi berhenti di frame awal.
class LoginIllustration extends StatefulWidget {
  final double height;

  const LoginIllustration({super.key, this.height = 150});

  @override
  State<LoginIllustration> createState() => _LoginIllustrationState();
}

class _LoginIllustrationState extends State<LoginIllustration> with SingleTickerProviderStateMixin {
  late final AnimationController controller = AnimationController(vsync: this, duration: const Duration(seconds: 3));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      controller
        ..stop()
        ..value = 0;
    } else if (!controller.isAnimating) {
      controller.repeat();
    }
  }

  @override
  void dispose() {
    // Ticker dihentikan saat layar dibuang; TickerMode membekukannya saat route tidak terlihat.
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Ilustrasi buku dan toga',
    image: true,
    child: SizedBox(
      height: widget.height,
      width: widget.height * 5 / 3,
      child: RepaintBoundary(
        child: AnimatedBuilder(
          animation: controller,
          builder: (context, _) => CustomPaint(painter: _BookPainter(controller.value)),
        ),
      ),
    ),
  );
}

class _BookPainter extends CustomPainter {
  final double t;

  _BookPainter(this.t);

  @override
  void paint(Canvas canvas, Size size) {
    // Sistem koordinat desain 150 x 90 (sama dengan mockup), diskalakan ke ukuran widget.
    final scale = math.min(size.width / 150, size.height / 90);
    canvas.translate((size.width - 150 * scale) / 2, (size.height - 90 * scale) / 2);
    canvas.scale(scale);

    final outline = Paint()
      ..color = AppColors.navy
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeJoin = StrokeJoin.round;

    // Titik berkelip, fase berbeda.
    for (final (index, point) in const [Offset(20, 18), Offset(132, 12), Offset(140, 60)].indexed) {
      final phase = (t + index / 3) % 1;
      final opacity = 0.2 + 0.8 * (0.5 - 0.5 * math.cos(phase * 2 * math.pi));
      canvas.drawCircle(point, index == 2 ? 2.5 : 3, Paint()..color = AppColors.amber.withValues(alpha: opacity));
    }

    // Halaman kiri (navy muda) dan kanan (putih).
    final left = Path()..moveTo(15, 40)..lineTo(75, 50)..lineTo(75, 88)..lineTo(15, 78)..close();
    final right = Path()..moveTo(135, 40)..lineTo(75, 50)..lineTo(75, 88)..lineTo(135, 78)..close();
    canvas.drawPath(left, Paint()..color = AppColors.navySoft);
    canvas.drawPath(left, outline);
    canvas.drawPath(right, Paint()..color = AppColors.surface);
    canvas.drawPath(right, outline);

    // Halaman yang berbalik: skala-X 1 → -1 → 1 berporos di punggung buku (x = 75).
    final flip = _flipScale(t);
    canvas.save();
    canvas.translate(75, 0);
    canvas.scale(flip, 1);
    final page = Path()..moveTo(0, 50)..lineTo(52, 42)..lineTo(52, 79)..lineTo(0, 87)..close();
    canvas.drawPath(page, Paint()..color = flip < 0 ? AppColors.navySoft : AppColors.surface);
    canvas.drawPath(page, Paint()..color = AppColors.navy.withValues(alpha: 0.35)..style = PaintingStyle.stroke..strokeWidth = 1.5);
    canvas.restore();

    // Toga naik-turun 8 px dan miring ±4°.
    final wave = math.sin(t * 2 * math.pi);
    canvas.save();
    canvas.translate(75, 20 - 4 + wave * -4);
    canvas.rotate(wave * 4 * math.pi / 180 - 0.5 * math.pi / 180);
    canvas.translate(-75, -20);
    final board = Path()..moveTo(48, 20)..lineTo(75, 8)..lineTo(102, 20)..lineTo(75, 32)..close();
    canvas.drawPath(board, Paint()..color = AppColors.navyPressed);
    canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(62, 24, 26, 9), const Radius.circular(2)), Paint()..color = AppColors.navy);
    canvas.drawLine(const Offset(102, 20), const Offset(102, 34), Paint()..color = AppColors.amber..strokeWidth = 2..strokeCap = StrokeCap.round);
    canvas.drawCircle(const Offset(102, 35), 2, Paint()..color = AppColors.amber);
    canvas.restore();
  }

  /// Diam sebentar, berbalik, diam, lalu kembali (seperti keyframe mockup).
  double _flipScale(double t) {
    double ease(double x) => 0.5 - 0.5 * math.cos(x.clamp(0, 1) * math.pi);
    if (t < 0.15) return 1;
    if (t < 0.45) return 1 - 2 * ease((t - 0.15) / 0.30);
    if (t < 0.60) return -1;
    if (t < 0.90) return -1 + 2 * ease((t - 0.60) / 0.30);
    return 1;
  }

  @override
  bool shouldRepaint(_BookPainter oldDelegate) => oldDelegate.t != t;
}
