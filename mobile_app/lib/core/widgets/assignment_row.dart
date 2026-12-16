import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import 'list_group.dart';

const _monthNames = ['JAN', 'FEB', 'MAR', 'APR', 'MEI', 'JUN', 'JUL', 'AGU', 'SEP', 'OKT', 'NOV', 'DES'];

/// Baris tugas dengan kolom tanggal deadline di kiri (DESIGN_SYSTEM.md §6.4).
/// Dipakai di dalam [ListGroup]. Hanya menampilkan data; aksi lewat [onTap].
class AssignmentRow extends StatelessWidget {
  final String title;

  /// Mis. "IF301 · Pemrograman Mobile".
  final String? courseLabel;
  final DateTime? deadline;

  /// Teks deadline lengkap untuk pembaca layar, mis. "Deadline: 8/12/2026 16:59".
  final String deadlineLabel;

  /// Baris bawah: status tugas (mahasiswa) atau jumlah pengumpulan (dosen).
  final Widget? footer;

  /// Deadline < 24 jam dan belum dikumpulkan: tanggal berwarna amber.
  final bool urgent;

  /// Tampilkan jam di bawah bulan; false bila layar hanya menampilkan tanggal deadline.
  final bool showTime;
  final VoidCallback? onTap;

  const AssignmentRow({
    super.key,
    required this.title,
    required this.deadline,
    required this.deadlineLabel,
    this.courseLabel,
    this.footer,
    this.urgent = false,
    this.showTime = true,
    this.onTap,
  });

  /// Perhitungan tampilan saja: deadline belum lewat, tersisa < 24 jam, dan status bukan "Sudah dikumpulkan".
  static bool isUrgent(DateTime? deadline, String? status, {DateTime? now}) {
    if (deadline == null || status == 'Sudah dikumpulkan') return false;
    final remaining = deadline.difference(now ?? DateTime.now());
    return !remaining.isNegative && remaining < const Duration(hours: 24);
  }

  @override
  Widget build(BuildContext context) {
    final dateColor = urgent ? AppColors.amber : AppColors.ink;
    final local = deadline;
    return ListRow(
      onTap: onTap,
      crossAxisAlignment: CrossAxisAlignment.start,
      leading: Semantics(
        label: deadlineLabel,
        excludeSemantics: true,
        // Kolom tanggal di wadah tonal: emas muda bila mendesak, navy muda selain itu.
        child: Container(
          width: 52,
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.s4),
          decoration: BoxDecoration(
            color: urgent ? AppColors.goldSoft : AppColors.primarySoft,
            borderRadius: BorderRadius.circular(AppRadius.md),
          ),
          child: Column(
            children: [
              Text(
                local == null ? '-' : '${local.day}',
                style: AppText.dataLarge.copyWith(fontSize: 22, height: 26 / 22, color: dateColor),
              ),
              Text(local == null ? '' : _monthNames[local.month - 1], style: AppText.overline.copyWith(color: dateColor)),
              if (showTime)
                Text(
                  local == null ? '' : '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}',
                  style: AppText.data.copyWith(fontSize: 12, height: 16 / 12, color: AppColors.inkMuted),
                ),
            ],
          ),
        ),
      ),
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (courseLabel != null) ...[Text(courseLabel!, style: AppText.caption, maxLines: 1, overflow: TextOverflow.ellipsis), const SizedBox(height: 2)],
          Text(title, style: AppText.bodyStrong),
        ],
      ),
      subtitle: footer == null
          ? null
          : Padding(
              padding: const EdgeInsets.only(top: AppSpacing.s4),
              child: footer,
            ),
    );
  }
}
