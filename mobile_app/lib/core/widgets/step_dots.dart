import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

/// Indikator langkah: titik selesai/aktif biru (aktif lebih panjang), sisanya abu-abu.
class StepDots extends StatelessWidget {
  final int total;
  // Indeks langkah aktif (mulai 0).
  final int current;

  const StepDots({super.key, required this.total, required this.current});

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Langkah ${current + 1} dari $total',
    child: ExcludeSemantics(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var index = 0; index < total; index++)
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              margin: const EdgeInsets.symmetric(horizontal: 3),
              width: index == current ? 22 : 8,
              height: 8,
              decoration: BoxDecoration(
                color: index <= current ? AppColors.primary : AppColors.border,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
        ],
      ),
    ),
  );
}
