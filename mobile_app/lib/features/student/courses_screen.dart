import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../core/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/list_group.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/error_state.dart';
import '../../core/widgets/section_header.dart';
import '../../core/widgets/skeleton_box.dart';
import '../../services/student_service.dart';

/// Daftar kelas mahasiswa: periode aktif di atas, periode lama di bawah ("Riwayat").
class CoursesScreen extends StatefulWidget {
  // Dapat diganti saat pengujian.
  final StudentService? service;
  const CoursesScreen({super.key, this.service});
  @override
  State<CoursesScreen> createState() => _CoursesScreenState();
}

class _CoursesScreenState extends State<CoursesScreen> {
  late final service = widget.service ?? StudentService();
  bool loading = true;
  String? error;
  List<dynamic> classes = [];

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    setState(() { loading = true; error = null; });
    try { classes = await service.getClasses(); } on DioException catch (e) { error = ApiClient.mapError(e); }
    finally { if (mounted) setState(() => loading = false); }
  }

  Widget _row(Map<String, dynamic> item) {
    final course = Map<String, dynamic>.from(item['course'] as Map? ?? {});
    final lecturers = List<dynamic>.from(item['lecturers'] as List? ?? []);
    final lecturerText = lecturers.map((l) => l['isCoordinator'] == true ? '${l['name']} (koordinator)' : '${l['name']}').join(', ');
    return ListRow(
      crossAxisAlignment: CrossAxisAlignment.start,
      title: Text(course['name']?.toString() ?? ''),
      subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('${course['code'] ?? ''} · ${course['credits']} SKS · ${item['classGroupName'] ?? ''}', style: AppText.dataCaption),
        if (lecturerText.isNotEmpty) Text('Dosen: $lecturerText', style: AppText.caption),
      ]),
      onTap: () => context.push('/classes/${item['id']}'),
    );
  }

  /// Kelompokkan riwayat per periode agar urutan dari server (terbaru dulu) tetap terjaga.
  List<Widget> _history(List<dynamic> history) {
    final groups = <String, List<dynamic>>{};
    for (final item in history) {
      groups.putIfAbsent((item['period'] as Map?)?['label']?.toString() ?? '', () => []).add(item);
    }
    return [
      for (final entry in groups.entries) ...[
        Padding(padding: const EdgeInsets.only(top: AppSpacing.s8, bottom: AppSpacing.s8), child: Text(entry.key, style: AppText.caption)),
        ListGroup(children: [for (final item in entry.value) _row(Map<String, dynamic>.from(item))]),
      ],
    ];
  }

  @override
  Widget build(BuildContext context) {
    final active = classes.where((c) => (c['period'] as Map?)?['isActive'] == true).toList();
    final history = classes.where((c) => (c['period'] as Map?)?['isActive'] != true).toList();
    final activeLabel = active.isEmpty ? '' : (active.first['period'] as Map?)?['label']?.toString() ?? '';
    return Scaffold(
      appBar: AppBar(title: const Text('Mata Kuliah')),
      body: loading
        ? ListView(padding: const EdgeInsets.all(AppSpacing.gutter), children: const [SkeletonCard(), SizedBox(height: AppSpacing.s12), SkeletonCard()])
        : error != null
          ? ErrorState(message: error!, onRetry: _load)
          : classes.isEmpty
            ? const EmptyState(icon: Icons.menu_book_rounded, title: 'Belum ada mata kuliah yang diambil.', description: 'Kelas muncul setelah admin prodi membukanya untuk rombel Anda.')
            : RefreshIndicator(
                onRefresh: _load,
                child: ListView(padding: const EdgeInsets.fromLTRB(AppSpacing.gutter, AppSpacing.s8, AppSpacing.gutter, AppSpacing.s32), children: [
                  SectionHeader(title: activeLabel.isEmpty ? 'Semester ini' : 'Semester ini · $activeLabel'),
                  if (active.isEmpty)
                    Text('Belum ada kelas pada periode aktif.', style: AppText.body.copyWith(color: AppColors.inkMuted))
                  else
                    ListGroup(children: [for (final item in active) _row(Map<String, dynamic>.from(item))]),
                  if (history.isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.section),
                    const SectionHeader(title: 'Riwayat'),
                    ..._history(history),
                  ],
                ]),
              ),
    );
  }
}
