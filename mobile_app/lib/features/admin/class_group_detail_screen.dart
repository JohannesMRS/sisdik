import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../core/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/confirm_dialog.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/error_state.dart';
import '../../core/widgets/list_group.dart';
import '../../core/widgets/secondary_button.dart';
import '../../core/widgets/section_header.dart';
import '../../core/widgets/skeleton_box.dart';
import '../../services/admin_service.dart';
import 'student_form_screen.dart' show studentStatusLabels;

/// Detail rombel: semester berjalan, dosen wali, daftar mahasiswa, dan aksi massal.
class ClassGroupDetailScreen extends StatefulWidget {
  final String groupId;
  final AdminService? service;
  const ClassGroupDetailScreen({super.key, required this.groupId, this.service});
  @override
  State<ClassGroupDetailScreen> createState() => _ClassGroupDetailScreenState();
}

class _ClassGroupDetailScreenState extends State<ClassGroupDetailScreen> {
  late final service = widget.service ?? AdminService();
  bool loading = true;
  String? error;
  Map<String, dynamic>? data;

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    setState(() { loading = true; error = null; });
    try { data = await service.getClassGroup(widget.groupId); }
    on DioException catch (e) { error = ApiClient.mapError(e); }
    finally { if (mounted) setState(() => loading = false); }
  }

  Future<void> _snack(String message) async {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _markGraduated() async {
    final confirmed = await ConfirmDialog.show(
      context,
      title: 'Tandai lulus semua',
      content: 'Semua mahasiswa ${data!['name']} akan berstatus Lulus.',
      actionLabel: 'Tandai lulus',
    );
    if (!confirmed) return;
    try {
      final result = await service.setClassGroupStatus(widget.groupId, 'lulus');
      await _snack('${result['count']} mahasiswa ditandai lulus.');
      await _load();
    } on DioException catch (e) {
      await _snack(ApiClient.mapError(e));
    }
  }

  Future<void> _delete() async {
    final confirmed = await ConfirmDialog.show(context, title: 'Hapus rombel', content: 'Rombel yang masih berisi mahasiswa tidak bisa dihapus.', actionLabel: 'Hapus', destructive: true);
    if (!confirmed) return;
    try {
      await service.deleteClassGroup(widget.groupId);
      await _snack('Rombel dihapus.');
      if (mounted) Navigator.of(context).maybePop();
    } on DioException catch (e) {
      await _snack(ApiClient.mapError(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final group = data;
    return Scaffold(
      appBar: AppBar(
        title: Text(group?['name']?.toString() ?? 'Rombel'),
        actions: [
          if (group != null)
            IconButton(
              tooltip: 'Edit rombel',
              icon: const Icon(Icons.edit_outlined),
              onPressed: () async {
                await context.push('/admin/class-groups/${widget.groupId}/edit');
                if (mounted) await _load();
              },
            ),
        ],
      ),
      body: loading
          ? ListView(padding: const EdgeInsets.all(AppSpacing.gutter), children: const [SkeletonCard()])
          : error != null || group == null
          ? ErrorState(message: error ?? 'Data tidak ditemukan.', onRetry: _load)
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(AppSpacing.gutter, AppSpacing.s8, AppSpacing.gutter, AppSpacing.s32),
                children: [
                  Text(
                    [
                      group['studyProgram']?['name'] ?? '-',
                      'Angkatan ${group['cohortYear']}',
                      group['semester'] == null ? 'Tanpa periode aktif' : 'Semester ${group['semester']}',
                    ].join(' · '),
                    style: AppText.caption,
                  ),
                  const SizedBox(height: AppSpacing.s4),
                  Text('Dosen wali: ${group['advisor'] is Map ? group['advisor']['name'] : '-'}', style: AppText.caption),
                  const SizedBox(height: AppSpacing.section),
                  ListGroup(
                    children: [
                      ListRow(
                        onTap: () async {
                          await context.push('/admin/class-groups/${widget.groupId}/classes', extra: group['name']);
                          if (mounted) await _load();
                        },
                        leading: const Icon(Icons.class_outlined, color: AppColors.navy),
                        title: const Text('Kelas semester ini'),
                        subtitle: Text('Buka MK, pilih dosen dan koordinator', style: AppText.caption),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.section),
                  SectionHeader(title: 'Mahasiswa (${(group['students'] as List).length})'),
                  if ((group['students'] as List).isEmpty)
                    const EmptyState(icon: Icons.school_rounded, title: 'Belum ada mahasiswa.', description: 'Pilih rombel ini di form mahasiswa atau import CSV.')
                  else
                    ListGroup(
                      children: [
                        for (final student in group['students'] as List)
                          ListRow(
                            onTap: () => context.push('/admin/students/${student['id']}'),
                            title: Text(student['name']?.toString() ?? '-'),
                            subtitle: Text(
                              '${student['nim']} · ${studentStatusLabels[student['status']] ?? '-'}${student['semester'] == null ? '' : ' · Smt ${student['semester']}'}',
                              style: AppText.dataCaption,
                            ),
                          ),
                      ],
                    ),
                  const SizedBox(height: AppSpacing.section),
                  if ((group['students'] as List).isNotEmpty)
                    SecondaryButton(label: 'Tandai lulus semua', icon: Icons.school_outlined, onPressed: _markGraduated)
                  else
                    SecondaryButton(label: 'Hapus rombel', icon: Icons.delete_outline_rounded, destructive: true, onPressed: _delete),
                ],
              ),
            ),
    );
  }
}
