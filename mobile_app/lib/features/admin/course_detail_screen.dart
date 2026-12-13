import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../core/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/confirm_dialog.dart';
import '../../core/widgets/error_state.dart';
import '../../core/widgets/secondary_button.dart';
import '../../core/widgets/section_header.dart';
import '../../core/widgets/skeleton_box.dart';
import '../../services/admin_service.dart';
import 'admin_widgets.dart';

/// Detail mata kuliah: info, kelas yang membukanya (dosen + anggota), edit, dan hapus.
class AdminCourseDetailScreen extends StatefulWidget {
  final String courseId;
  final AdminService? service;
  const AdminCourseDetailScreen({super.key, required this.courseId, this.service});
  @override
  State<AdminCourseDetailScreen> createState() => _AdminCourseDetailScreenState();
}

class _AdminCourseDetailScreenState extends State<AdminCourseDetailScreen> {
  late final service = widget.service ?? AdminService();
  bool loading = true;
  String? error;
  Map<String, dynamic>? course;

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    setState(() { loading = true; error = null; });
    try { course = await service.getCourse(widget.courseId); }
    on DioException catch (e) { error = ApiClient.mapError(e); }
    finally { if (mounted) setState(() => loading = false); }
  }

  void _message(String text) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  Future<void> _delete() async {
    final confirmed = await ConfirmDialog.show(
      context,
      title: 'Hapus mata kuliah',
      content: 'Mata kuliah yang sudah dibuka sebagai kelas tidak bisa dihapus.',
      actionLabel: 'Hapus',
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    try {
      await service.deleteCourse(widget.courseId);
      if (!mounted) return;
      _message('Mata kuliah dihapus.');
      Navigator.of(context).maybePop();
    } on DioException catch (e) {
      if (mounted) _message(ApiClient.mapError(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = course;
    return Scaffold(
      appBar: AppBar(title: const Text('Detail Mata Kuliah')),
      body: loading
          ? ListView(
              padding: const EdgeInsets.all(AppSpacing.gutter),
              children: const [
                SkeletonCard(),
                SizedBox(height: AppSpacing.s12),
                SkeletonCard(),
              ],
            )
          : error != null || data == null
          ? ErrorState(message: error ?? 'Data tidak ditemukan.', onRetry: _load)
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(AppSpacing.gutter, AppSpacing.s8, AppSpacing.gutter, AppSpacing.s32),
                children: [
                  Text(data['name']?.toString() ?? '-', style: AppText.title),
                  const SizedBox(height: AppSpacing.s4),
                  Text(
                    '${data['code']} · ${data['credits']} SKS · Semester ${data['semester']} · ${data['studyProgram'] is Map ? data['studyProgram']['code'] : 'Umum'}',
                    style: AppText.caption.copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
                  ),
                  Text('${data['studentCount'] ?? 0} mahasiswa', style: AppText.caption.copyWith(fontFeatures: const [FontFeature.tabularFigures()])),
                  const SizedBox(height: AppSpacing.section),
                  const SectionHeader(title: 'Kelas'),
                  ClassSummaryList(
                    classes: List<dynamic>.from(data['classes'] ?? const []),
                    emptyTitle: 'Belum dibuka sebagai kelas.',
                    emptyDescription: 'Kelas dibuka dari Rombel › Kelas semester ini.',
                    onReturn: _load,
                  ),
                  const SizedBox(height: AppSpacing.section),
                  const SectionHeader(title: 'Data'),
                  SecondaryButton(
                    label: 'Edit mata kuliah',
                    icon: Icons.edit_outlined,
                    onPressed: () async {
                      await context.push('/admin/courses/${widget.courseId}/edit');
                      if (mounted) await _load();
                    },
                  ),
                  const SizedBox(height: AppSpacing.s8),
                  SecondaryButton(label: 'Hapus mata kuliah', icon: Icons.delete_outline_rounded, destructive: true, onPressed: _delete),
                  const SizedBox(height: AppSpacing.s4),
                  Text('Tidak bisa dihapus bila sudah dibuka sebagai kelas.', style: AppText.caption),
                ],
              ),
            ),
    );
  }
}
