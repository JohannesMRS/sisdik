import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import 'status_text.dart';

/// Status tugas dari backend ditampilkan dengan ikon + warna + teks (tanpa badge).
/// Ikon terisi hanya untuk status selesai; sisanya outline.
class AssignmentStatus extends StatelessWidget {
  final String? status;

  const AssignmentStatus({super.key, required this.status});

  @override
  Widget build(BuildContext context) {
    final text = status ?? '-';
    return switch (text) {
      'Sudah dikumpulkan' => StatusText(text: text, icon: Icons.check_circle_rounded, color: AppColors.success),
      'Lewat deadline' => StatusText(text: text, icon: Icons.event_busy_outlined, color: AppColors.danger),
      _ => StatusText(text: text, icon: Icons.pending_actions_outlined, color: AppColors.amber),
    };
  }
}
