import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';
import '../../core/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/confirm_dialog.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/error_state.dart';
import '../../core/widgets/skeleton_box.dart';
import '../../core/widgets/status_text.dart';
import '../../core/widgets/section_header.dart';
import '../../core/widgets/secondary_button.dart';
import '../../core/widgets/profile_avatar.dart';
import '../../core/widgets/info_tile.dart';
import '../../services/lecturer_service.dart';
import '../../core/formatters.dart';

class LecturerSubmissionListScreen extends StatefulWidget {
  final String assignmentId;
  // Dapat diganti saat pengujian.
  final LecturerService? service;
  const LecturerSubmissionListScreen({super.key, required this.assignmentId, this.service});
  @override
  State<LecturerSubmissionListScreen> createState() => _LecturerSubmissionListScreenState();
}

class _LecturerSubmissionListScreenState extends State<LecturerSubmissionListScreen> {
  late final service = widget.service ?? LecturerService();
  bool loading = true;
  String? error;
  Map<String, dynamic>? data;

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    setState(() { loading = true; error = null; });
    try { data = await service.getSubmissions(widget.assignmentId); }
    on DioException catch (e) { error = ApiClient.mapError(e); }
    finally { if (mounted) setState(() => loading = false); }
  }

  Future<void> _openFile(Map<String, dynamic> submission) async {
    try {
      final downloaded = await service.downloadSubmission(submission['id'].toString());
      final directory = await getApplicationDocumentsDirectory();
      final file = File('${directory.path}/${downloaded['filename']}');
      await file.writeAsBytes(List<int>.from(downloaded['bytes']));
      await OpenFilex.open(file.path);
    } on DioException catch (e) { setState(() => error = ApiClient.mapError(e)); }
    catch (_) { setState(() => error = 'File tidak dapat dibuka.'); }
  }

  Future<void> _delete() async {
    final confirmed = await ConfirmDialog.show(context, title: 'Hapus tugas', content: 'Hapus tugas ini?', actionLabel: 'Hapus', destructive: true);
    if (!confirmed) return;
    try { await service.deleteAssignment(widget.assignmentId); if (mounted) context.pop(); }
    on DioException catch (e) { setState(() => error = ApiClient.mapError(e)); }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Pengumpulan')),
    body: loading
      ? const Padding(padding: EdgeInsets.all(AppSpacing.lg), child: SkeletonCard())
      : error != null && data == null
        ? ErrorState(message: error!, onRetry: _load)
        : data == null
          ? const EmptyState(title: 'Tugas tidak tersedia.', description: '')
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.sm, AppSpacing.lg, AppSpacing.xxl), children: [
                Text('${data!['assignment']['courseCode']} · ${data!['assignment']['courseName']}', style: AppText.support.copyWith(color: AppColors.primary, fontWeight: FontWeight.w500)),
                const SizedBox(height: AppSpacing.xs),
                Text(data!['assignment']['title']?.toString() ?? '', style: AppText.pageHeading),
                const SizedBox(height: AppSpacing.md),
                AppCard(child: InfoTile(label: 'Deadline', value: formatDateTime(parseDeadline(data!['assignment']['deadline'])), icon: Icons.schedule_rounded)),
                const SizedBox(height: AppSpacing.md),
                Row(children: [
                  Expanded(child: SecondaryButton(label: 'Ubah', icon: Icons.edit_rounded, onPressed: () async {
                    // Muat ulang setelah form ditutup agar judul/deadline terbaru langsung tampil.
                    await context.push('/lecturer/courses/${data!['assignment']['courseId']}/assignments/${widget.assignmentId}/edit');
                    if (mounted) await _load();
                  })),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(child: SecondaryButton(label: 'Hapus', icon: Icons.delete_outline_rounded, destructive: true, onPressed: _delete)),
                ]),
                if (error != null) ...[
                  const SizedBox(height: AppSpacing.md),
                  StatusText(text: error!, icon: Icons.error_outline_rounded, color: AppColors.error),
                ],
                const SizedBox(height: AppSpacing.xl),
                Builder(builder: (_) {
                  final submissions = List<dynamic>.from(data!['submissions'] as List? ?? []);
                  return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    SectionHeader(title: 'Mahasiswa mengumpulkan (${submissions.length})'),
                    if (submissions.isEmpty)
                      const EmptyState(icon: Icons.hourglass_empty_rounded, title: 'Belum ada mahasiswa yang mengumpulkan.', description: '')
                    else
                      for (final item in submissions)
                        Builder(builder: (_) {
                          final submission = Map<String, dynamic>.from(item);
                          return Padding(
                            padding: const EdgeInsets.only(bottom: AppSpacing.md),
                            child: AppCard(
                              onTap: () => _openFile(submission),
                              child: Row(children: [
                                ProfileAvatar(name: submission['studentName']?.toString(), size: 40),
                                const SizedBox(width: AppSpacing.md),
                                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                  Text(submission['studentName']?.toString() ?? '', style: AppText.cardHeading),
                                  Text('NIM ${submission['nim']} · ${formatDateTime(parseDeadline(submission['submittedAt']))}', style: AppText.support),
                                  const SizedBox(height: AppSpacing.xs),
                                  Text(submission['originalFilename']?.toString() ?? '', style: AppText.body.copyWith(color: AppColors.primary), overflow: TextOverflow.ellipsis),
                                  if (submission['isLatest'] == true)
                                    const StatusText(text: 'Versi terbaru', icon: Icons.verified_rounded, color: AppColors.success),
                                ])),
                                const Icon(Icons.download_rounded, color: AppColors.primary),
                              ]),
                            ),
                          );
                        }),
                  ]);
                }),
              ]),
            ),
  );
}
