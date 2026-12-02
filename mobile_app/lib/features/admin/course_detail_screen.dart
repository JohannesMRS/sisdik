import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../core/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/list_group.dart';
import '../../core/widgets/app_bottom_sheet.dart';
import '../../core/widgets/confirm_dialog.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/error_state.dart';
import '../../core/widgets/secondary_button.dart';
import '../../core/widgets/section_header.dart';
import '../../core/widgets/skeleton_box.dart';
import '../../services/admin_service.dart';

/// Detail mata kuliah: info, dosen pengampu (tambah/lepas), edit, dan hapus.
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

  Future<void> _addLecturer() async {
    List<dynamic> lecturers;
    try {
      lecturers = await service.getLecturers();
    } on DioException catch (e) {
      _message(ApiClient.mapError(e));
      return;
    }
    if (!mounted) return;
    final assignedIds = {for (final item in course?['lecturers'] as List? ?? const []) item['id']};
    // Hanya dosen aktif yang belum mengampu MK ini.
    final candidates = lecturers.where((item) => item['isActive'] == true && !assignedIds.contains(item['id'])).toList();
    final chosen = await AppBottomSheet.show<String>(
      context,
      title: 'Tambah dosen pengampu',
      child: candidates.isEmpty
          ? const Padding(
              padding: EdgeInsets.all(AppSpacing.s24),
              child: Text('Semua dosen aktif sudah mengampu mata kuliah ini.', style: AppText.caption),
            )
          : ConstrainedBox(
              constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.5),
              child: ListView(shrinkWrap: true, children: [
                for (final lecturer in candidates)
                  ListTile(
                    leading: const Icon(Icons.person_rounded, color: AppColors.navy),
                    title: Text(lecturer['name'].toString(), style: AppText.bodyMedium),
                    subtitle: Text('NIP ${lecturer['nip']}', style: AppText.caption),
                    onTap: () => Navigator.of(context).pop(lecturer['id'].toString()),
                  ),
              ]),
            ),
    );
    if (chosen == null || !mounted) return;
    try {
      await service.assignLecturer(widget.courseId, chosen);
      await _load();
    } on DioException catch (e) {
      if (mounted) _message(ApiClient.mapError(e));
    }
  }

  Future<void> _removeLecturer(Map<String, dynamic> lecturer) async {
    final confirmed = await ConfirmDialog.show(
      context,
      title: 'Lepas dosen',
      content: 'Lepas ${lecturer['name']} dari mata kuliah ini?',
      actionLabel: 'Lepas',
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    try {
      await service.unassignLecturer(widget.courseId, lecturer['id'].toString());
      await _load();
    } on DioException catch (e) {
      if (mounted) _message(ApiClient.mapError(e));
    }
  }

  Future<void> _delete() async {
    final confirmed = await ConfirmDialog.show(
      context,
      title: 'Hapus mata kuliah',
      content: 'Mata kuliah yang sudah punya tugas tidak bisa dihapus. Relasi mahasiswa dan dosen ikut terhapus.',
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
    final lecturers = List<dynamic>.from(data?['lecturers'] ?? const []);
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
                  SectionHeader(title: 'Dosen pengampu', actionLabel: 'Tambah', onAction: _addLecturer),
                  if (lecturers.isEmpty)
                    const EmptyState(icon: Icons.person_off_rounded, title: 'Belum ada dosen pengampu.', description: 'Tekan Tambah untuk memilih dosen.')
                  else
                    ListGroup(
                      children: [
                        for (final item in lecturers)
                          Builder(
                            builder: (_) {
                              final lecturer = Map<String, dynamic>.from(item);
                              return ListRow(
                                title: Text(lecturer['name']?.toString() ?? '-', style: AppText.bodyMedium),
                                subtitle: Text(
                                  'NIP ${lecturer['nip']}${lecturer['isActive'] == false ? ' · Nonaktif' : ''}',
                                  style: AppText.caption.copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
                                ),
                                // Ikon "lepas orang", bukan X merah yang terbaca sebagai "tutup".
                                trailing: IconButton(
                                  tooltip: 'Lepas dosen',
                                  icon: const Icon(Icons.person_remove_outlined, color: AppColors.danger),
                                  onPressed: () => _removeLecturer(lecturer),
                                ),
                              );
                            },
                          ),
                      ],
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
                  Text('Tidak bisa dihapus bila sudah ada tugas.', style: AppText.caption),
                ],
              ),
            ),
    );
  }
}
