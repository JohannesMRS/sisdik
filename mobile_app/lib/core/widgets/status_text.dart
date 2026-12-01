import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

/// Status berupa ikon + teks (tanpa badge); informasi tidak hanya dibedakan lewat warna.
class StatusText extends StatelessWidget {
  final String text;
  final IconData icon;
  final Color color;

  const StatusText({super.key, required this.text, required this.icon, required this.color});

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, size: 16, color: color),
      const SizedBox(width: AppSpacing.xs),
      Flexible(child: Text(text, style: AppText.support.copyWith(color: color, fontWeight: FontWeight.w500))),
    ],
  );
}
