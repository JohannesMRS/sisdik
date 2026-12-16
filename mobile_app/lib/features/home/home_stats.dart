import 'package:flutter/material.dart';
import '../../core/formatters.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/stat_tile.dart';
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

/// Ubin ringkasan dalam baris; `perRow` ubin per baris, tinggi seragam per baris.
class StatTileGrid extends StatelessWidget {
  final List<StatTileData> items;
  final int perRow;
  const StatTileGrid({super.key, required this.items, this.perRow = 3});

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();
    final rows = <Widget>[];
    for (var start = 0; start < items.length; start += perRow) {
      final chunk = items.skip(start).take(perRow).toList();
      if (rows.isNotEmpty) rows.add(const SizedBox(height: AppSpacing.s12));
      rows.add(IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (final (index, item) in chunk.indexed) ...[
            if (index > 0) const SizedBox(width: AppSpacing.s12),
            Expanded(child: StatTile(icon: item.icon, label: item.label, value: item.value, tone: item.tone)),
          ],
          // Sisa kolom kosong agar lebar ubin tetap sama.
          for (var i = chunk.length; i < perRow; i++) ...[const SizedBox(width: AppSpacing.s12), const Expanded(child: SizedBox())],
        ]),
      ));
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: rows);
  }
}
