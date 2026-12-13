import 'dart:io';
import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';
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
import '../../core/widgets/key_value.dart';
import '../../core/widgets/list_group.dart';
import '../../services/student_service.dart';
import '../../core/formatters.dart';

class AssignmentDetailScreen extends StatefulWidget {
  final String assignmentId;
  // Dapat diganti saat pengujian.
  final StudentService? service;
  const AssignmentDetailScreen({super.key, required this.assignmentId, this.service});
  @override
  State<AssignmentDetailScreen> createState() => _AssignmentDetailScreenState();
}

class _AssignmentDetailScreenState extends State<AssignmentDetailScreen> {
  late final service = widget.service ?? StudentService();
  bool downloading = false;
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
    final picked = await FilePicker.pickFile(type: FileType.custom, allowedExtensions: ['pdf', 'docx', 'pptx', 'zip']);
    if (picked == null) return;
    final size = picked.lengthSync() ?? await picked.length();
    if (size == null || size > 10 * 1024 * 1024) {
      setState(() => error = 'Ukuran file maksimal 10 MB.');
      return;
    }
    setState(() { file = picked; error = null; });
  }

  Future<void> _openAttachment() async {
    setState(() { downloading = true; error = null; });
    try {
      final downloaded = await service.downloadAttachment(widget.assignmentId);
      final directory = await getApplicationDocumentsDirectory();
      final saved = File('${directory.path}/${downloaded['filename']}');
      await saved.writeAsBytes(List<int>.from(downloaded['bytes']));
      await OpenFilex.open(saved.path);
    } on DioException catch (e) { error = ApiClient.mapError(e); }
    catch (_) { error = 'File tidak dapat dibuka.'; }
    finally { if (mounted) setState(() => downloading = false); }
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
      ? const Padding(padding: EdgeInsets.all(AppSpacing.gutter), child: SkeletonCard())
      : error != null && assignment == null
        ? ErrorState(message: error!, onRetry: _load)
        : ListView(padding: const EdgeInsets.fromLTRB(AppSpacing.gutter, AppSpacing.s8, AppSpacing.gutter, AppSpacing.s32), children: [
            // Kepala: MK, judul, status, deadline, lalu deskripsi sebagai teks baca tanpa kartu.
            Text('${assignment!['courseCode']} · ${assignment!['courseName']}', style: AppText.caption),
            const SizedBox(height: AppSpacing.s4),
            Text(assignment!['title']?.toString() ?? '', style: AppText.title),
            const SizedBox(height: AppSpacing.s12),
            AssignmentStatus(status: assignment!['status']?.toString()),
            const SizedBox(height: AppSpacing.s16),
            KeyValue(label: 'Deadline', value: formatDateTime(parseDeadline(assignment!['deadline'])), isData: true),
            if ((assignment!['description']?.toString() ?? '').isNotEmpty) ...[
              const SizedBox(height: AppSpacing.s16),
              // Soal utuh, dapat diseleksi/disalin; baris kosong antarparagraf dipertahankan.
              SelectableText(assignment!['description'].toString(), style: AppText.body),
            ],
            if (assignment!['attachment'] is Map) ...[
              const SizedBox(height: AppSpacing.s16),
              ListGroup(children: [
                ListRow(
                  leading: const Icon(Icons.attach_file_rounded, color: AppColors.inkMuted),
                  title: Text(assignment!['attachment']['filename']?.toString() ?? '', overflow: TextOverflow.ellipsis),
                  subtitle: Text(formatFileSize(assignment!['attachment']['sizeBytes']), style: AppText.dataCaption),
                ),
              ]),
              const SizedBox(height: AppSpacing.s8),
              SecondaryButton(label: 'Unduh lampiran', icon: Icons.download_rounded, onPressed: downloading ? null : _openAttachment),
            ],
            const SizedBox(height: AppSpacing.section),
            const SectionHeader(title: 'Kumpulkan Tugas'),
            AppCard(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text('PDF, DOCX, PPTX, atau ZIP · maksimal 10 MB', style: AppText.caption),
              const SizedBox(height: AppSpacing.s12),
              if (file != null) ...[
                Row(children: [
                  const Icon(Icons.description_outlined, color: AppColors.inkMuted, size: 20),
                  const SizedBox(width: AppSpacing.s8),
                  Expanded(child: Text(file!.name, style: AppText.bodyMedium, overflow: TextOverflow.ellipsis)),
                  const SizedBox(width: AppSpacing.s8),
                  Text(formatFileSize(file!.lengthSync()), style: AppText.dataCaption),
                ]),
                const SizedBox(height: AppSpacing.s12),
              ],
              if (error != null) ...[
                StatusText(text: error!, icon: Icons.error_outline_rounded, color: AppColors.danger),
                const SizedBox(height: AppSpacing.s12),
              ],
              if (uploading) ...[
                ClipRRect(borderRadius: BorderRadius.circular(2), child: LinearProgressIndicator(value: progress, minHeight: 4)),
                const SizedBox(height: AppSpacing.s12),
              ],
              SecondaryButton(label: file == null ? 'Pilih File' : 'Ganti File', icon: Icons.attach_file_rounded, onPressed: uploading ? null : _pickFile),
              const SizedBox(height: AppSpacing.s8),
              PrimaryButton(label: 'Kirim', icon: Icons.upload_rounded, loading: uploading, onPressed: file == null || uploading ? null : _submit),
            ])),
            const SizedBox(height: AppSpacing.section),
            const SectionHeader(title: 'Riwayat Pengumpulan'),
            if (history.isEmpty)
              Text('Belum ada file dikumpulkan.', style: AppText.body.copyWith(color: AppColors.inkMuted))
            else
              ListGroup(children: [
                for (final item in history)
                  Builder(builder: (_) {
                    final row = Map<String, dynamic>.from(item);
                    return ListRow(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      leading: const Icon(Icons.insert_drive_file_outlined),
                      title: Text(row['originalFilename']?.toString() ?? '', style: AppText.bodyMedium, overflow: TextOverflow.ellipsis),
                      subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('${formatFileSize(row['sizeBytes'])} · ${formatDateTime(parseDeadline(row['submittedAt']))}', style: AppText.dataCaption),
                        if (row['isLatest'] == true) ...[
                          const SizedBox(height: AppSpacing.s4),
                          const StatusText(text: 'Versi terbaru', icon: Icons.verified_rounded, color: AppColors.success),
                        ],
                      ]),
                    );
                  }),
              ]),
          ]),
  );
}
