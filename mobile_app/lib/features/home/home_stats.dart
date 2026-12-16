import 'package:flutter/material.dart';
import '../../core/formatters.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/tonal_icon.dart';

/// Data satu ubin ringkasan beranda.
class StatTileData {
  final IconData icon;
  final String label;
  final String value;
  final Tone tone;
  const StatTileData({required this.icon, required this.label, required this.value, this.tone = Tone.primary});
}

/// Ringkasan mahasiswa: IPK, SKS lulus, tugas aktif. Data yang tidak tersedia tidak ditampilkan.
List<StatTileData> studentStats(Map profile, List assignments) => [
  if (double.tryParse(profile['gpa']?.toString() ?? '') != null)
    StatTileData(icon: Icons.school_rounded, label: 'IPK', value: formatGpa(profile['gpa'])),
  if (profile['totalCredits'] != null)
    StatTileData(icon: Icons.menu_book_rounded, label: 'SKS lulus', value: '${profile['totalCredits']}', tone: Tone.secondary),
  StatTileData(
    icon: Icons.assignment_rounded,
    label: 'Tugas aktif',
    // Aktif = belum dikumpulkan dan belum lewat deadline.
    value: '${assignments.where((a) => !const ['Sudah dikumpulkan', 'Lewat deadline'].contains((a as Map)['status'])).length}',
    tone: Tone.gold,
  ),
];

/// Ringkasan dosen: kelas aktif yang diampu dan tugas yang dibuat (null = belum dimuat).
List<StatTileData> lecturerStats(int? courseCount, int? assignmentCount) => [
  if (courseCount != null) StatTileData(icon: Icons.class_rounded, label: 'Kelas diampu', value: '$courseCount'),
  if (assignmentCount != null)
    StatTileData(icon: Icons.assignment_rounded, label: 'Tugas dibuat', value: '$assignmentCount', tone: Tone.gold),
];

/// Ringkasan admin dari GET /admin/summary.
List<StatTileData> adminStats(Map summary) => [
  StatTileData(icon: Icons.groups_rounded, label: 'Mahasiswa', value: '${summary['students'] ?? 0}'),
  StatTileData(icon: Icons.co_present_rounded, label: 'Dosen', value: '${summary['lecturers'] ?? 0}', tone: Tone.secondary),
  StatTileData(icon: Icons.account_tree_rounded, label: 'Prodi', value: '${summary['studyPrograms'] ?? 0}', tone: Tone.success),
  StatTileData(icon: Icons.menu_book_rounded, label: 'Mata kuliah', value: '${summary['courses'] ?? 0}', tone: Tone.gold),
];

/// Ringkasan sebagai satu baris teks: "3.50 IPK · 84 SKS lulus · 2 Tugas aktif" (angka mono), tanpa ubin.
class StatSummaryLine extends StatelessWidget {
  final List<StatTileData> items;
  const StatSummaryLine({super.key, required this.items});

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();
    return Wrap(spacing: AppSpacing.s12, runSpacing: AppSpacing.s4, children: [
      for (final item in items)
        Semantics(
          label: '${item.label} ${item.value}',
          excludeSemantics: true,
          child: Row(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
            Text(item.value, style: AppText.data.copyWith(fontWeight: FontWeight.w500)),
            const SizedBox(width: AppSpacing.s4),
            Text(item.label, style: AppText.caption),
          ]),
        ),
    ]);
  }
}
