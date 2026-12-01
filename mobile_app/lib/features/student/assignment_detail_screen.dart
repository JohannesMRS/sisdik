import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import '../../core/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/confirm_dialog.dart';
import '../../core/widgets/error_state.dart';
import '../../core/widgets/primary_button.dart';
import '../../core/widgets/skeleton_box.dart';
import '../../core/widgets/assignment_status.dart';
import '../../core/widgets/status_text.dart';
import '../../core/widgets/secondary_button.dart';
import '../../core/widgets/section_header.dart';
import '../../core/widgets/info_tile.dart';
import '../../services/student_service.dart';
import '../../core/formatters.dart';

class AssignmentDetailScreen extends StatefulWidget {
  final String assignmentId;
  const AssignmentDetailScreen({super.key, required this.assignmentId});
  @override
  State<AssignmentDetailScreen> createState() => _AssignmentDetailScreenState();
}

class _AssignmentDetailScreenState extends State<AssignmentDetailScreen> {
  final service = StudentService();
  bool loading = true;
  bool uploading = false;
  double progress = 0;
  String? error;
  Map<String, dynamic>? assignment;
  List<dynamic> history = [];
  PlatformFile? file;

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    setState(() { loading = true; error = null; });
    try {
      assignment = await service.getAssignmentDetail(widget.assignmentId);
      history = await service.getSubmissionHistory(widget.assignmentId);
    } on DioException catch (e) { error = ApiClient.mapError(e); }
    finally { if (mounted) setState(() => loading = false); }
  }

  Future<void> _pickFile() async {
    final picked = await FilePicker.pickFile(type: FileType.custom, allowedExtensions: ['pdf', 'docx', 'zip']);
    if (picked == null) return;
    final size = picked.lengthSync() ?? await picked.length();
    if (size == null || size > 10 * 1024 * 1024) {
      setState(() => error = 'Ukuran file maksimal 10 MB.');
      return;
    }
    setState(() { file = picked; error = null; });
  }

  Future<void> _submit() async {
    if (file == null) return;
    final confirmed = await ConfirmDialog.show(context, title: 'Kirim tugas', content: 'Kirim file "${file!.name}"?', actionLabel: 'Kirim');
    if (!confirmed) return;
    setState(() { uploading = true; progress = 0; error = null; });
    try {
      await service.uploadSubmission(widget.assignmentId, file!, onProgress: (sent, total) {
        if (total > 0 && mounted) setState(() => progress = sent / total);
      });
      file = null;
      await _load();
    } on DioException catch (e) {
      error = ApiClient.mapError(e);
    } catch (_) {
      error = 'File tidak dapat dibaca.';
    } finally {
      if (mounted) setState(() => uploading = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Detail Tugas')),
    body: loading
      ? const Padding(padding: EdgeInsets.all(AppSpacing.lg), child: SkeletonCard())
      : error != null && assignment == null
        ? ErrorState(message: error!, onRetry: _load)
        : ListView(padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.sm, AppSpacing.lg, AppSpacing.xxl), children: [
            Text('${assignment!['courseCode']} · ${assignment!['courseName']}', style: AppText.support.copyWith(color: AppColors.primary, fontWeight: FontWeight.w500)),
            const SizedBox(height: AppSpacing.xs),
            Text(assignment!['title']?.toString() ?? '', style: AppText.pageHeading),
            const SizedBox(height: AppSpacing.md),
            AppCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              InfoTile(label: 'Deadline', value: formatDateTime(parseDeadline(assignment!['deadline'])), icon: Icons.schedule_rounded),
              const SizedBox(height: AppSpacing.md),
              AssignmentStatus(status: assignment!['status']?.toString()),
              if ((assignment!['description']?.toString() ?? '').isNotEmpty) ...[
                const Divider(height: AppSpacing.xl),
                Text(assignment!['description'].toString(), style: AppText.body),
              ],
            ])),
            const SizedBox(height: AppSpacing.xl),
            const SectionHeader(title: 'Kumpulkan Tugas'),
            AppCard(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text('PDF, DOCX, atau ZIP · maksimal 10 MB', style: AppText.support),
              const SizedBox(height: AppSpacing.md),
              if (file != null) ...[
                Row(children: [
                  const Icon(Icons.description_rounded, color: AppColors.primary),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(child: Text(file!.name, style: AppText.bodyMedium, overflow: TextOverflow.ellipsis)),
                  Text(formatFileSize(file!.lengthSync()), style: AppText.support),
                ]),
                const SizedBox(height: AppSpacing.md),
              ],
              if (error != null) ...[
                StatusText(text: error!, icon: Icons.error_outline_rounded, color: AppColors.error),
                const SizedBox(height: AppSpacing.md),
              ],
              if (uploading) ...[
                ClipRRect(borderRadius: BorderRadius.circular(4), child: LinearProgressIndicator(value: progress, minHeight: 6)),
                const SizedBox(height: AppSpacing.md),
              ],
              SecondaryButton(label: file == null ? 'Pilih File' : 'Ganti File', icon: Icons.attach_file_rounded, onPressed: uploading ? null : _pickFile),
              const SizedBox(height: AppSpacing.sm),
              PrimaryButton(label: 'Kirim', icon: Icons.upload_rounded, loading: uploading, onPressed: file == null || uploading ? null : _submit),
            ])),
            const SizedBox(height: AppSpacing.xl),
            const SectionHeader(title: 'Riwayat Pengumpulan'),
            if (history.isEmpty) Text('Belum ada file dikumpulkan.', style: AppText.body.copyWith(color: AppColors.textSecondary)),
            for (final item in history)
              Builder(builder: (_) {
                final row = Map<String, dynamic>.from(item);
                return Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                  child: AppCard(child: Row(children: [
                    const Icon(Icons.insert_drive_file_rounded, color: AppColors.textSecondary),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(row['originalFilename']?.toString() ?? '', style: AppText.bodyMedium, overflow: TextOverflow.ellipsis),
                      Text('${formatFileSize(row['sizeBytes'])} · ${formatDateTime(parseDeadline(row['submittedAt']))}', style: AppText.support),
                      if (row['isLatest'] == true) ...[
                        const SizedBox(height: AppSpacing.xs),
                        const StatusText(text: 'Versi terbaru', icon: Icons.verified_rounded, color: AppColors.primary),
                      ],
                    ])),
                  ])),
                );
              }),
          ]),
  );
}
