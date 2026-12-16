import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

/// Fungsi warna untuk ikon tonal (Design System v3).
enum Tone { primary, secondary, gold, success, danger }

extension ToneColors on Tone {
  Color get foreground => switch (this) {
    Tone.primary => AppColors.primary,
    Tone.secondary => AppColors.secondary,
    Tone.gold => AppColors.gold,
    Tone.success => AppColors.success,
    Tone.danger => AppColors.danger,
  };

  Color get soft => switch (this) {
    Tone.primary => AppColors.primarySoft,
    Tone.secondary => AppColors.secondarySoft,
    Tone.gold => AppColors.goldSoft,
    Tone.success => AppColors.successSoft,
    Tone.danger => AppColors.dangerSoft,
  };
}

/// Ikon di wadah bulat berlatar tonal (radius ± 30% ukuran). Dekoratif: makna wajib ada di teks sebelahnya.
class TonalIcon extends StatelessWidget {
  final IconData icon;
  final Tone tone;
  final double size;

  const TonalIcon({super.key, required this.icon, this.tone = Tone.primary, this.size = 40});

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: SizedBox(
      width: size,
      height: size,
      child: DecoratedBox(
        decoration: BoxDecoration(color: tone.soft, borderRadius: BorderRadius.circular(size * 0.3)),
        child: Center(child: Icon(icon, color: tone.foreground, size: size * 0.5)),
      ),
    ),
  );
}
