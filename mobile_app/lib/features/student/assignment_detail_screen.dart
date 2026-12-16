import 'dart:io';
import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import '../../core/widgets/tonal_icon.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';
import '../../core/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_card.dart';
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
import 'submission_review_screen.dart';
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
  String? error;
  final answerController = TextEditingController();
  Map<String, dynamic>? assignment;
  List<dynamic> history = [];
  PlatformFile? file;

  @override
  void initState() {
    super.initState();
    // Jawaban yang diketik tetap ada saat kembali dari layar review; tombol ikut diperbarui.
    answerController.addListener(() => setState(() {}));
    _load();
  }

  @override
  void dispose() { answerController.dispose(); super.dispose(); }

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

  bool get _canReview => answerController.text.trim().isNotEmpty || file != null;

  /// Ke layar review; bila terkirim, muat ulang dan kosongkan isian.
  Future<void> _review() async {
    final sent = await Navigator.of(context).push<bool>(MaterialPageRoute(
      builder: (_) => SubmissionReviewScreen(
        assignmentId: widget.assignmentId,
        answerText: answerController.text,
        file: file,
        service: service,
      ),
    ));
    if (sent == true && mounted) {
      file = null;
      answerController.clear();
      await _load();
    }
  }

  /// Kiriman final: waktu, jawaban, file, lalu nilai bila sudah ada.
  List<Widget> _submitted(Map<String, dynamic> submission) {
    final fileInfo = submission['file'] is Map ? Map<String, dynamic>.from(submission['file']) : null;
    final answer = submission['answerText']?.toString() ?? '';
    final grade = assignment!['grade'] is Map ? Map<String, dynamic>.from(assignment!['grade']) : null;
    return [
      const SectionHeader(title: 'Pengumpulan Anda'),
      StatusText(
        text: 'Terkirim ${formatDateTime(parseDeadline(submission['submittedAt']))}',
        icon: Icons.check_circle_outline_rounded,
        color: AppColors.success,
      ),
      const SizedBox(height: AppSpacing.s12),
      if (answer.isNotEmpty) SelectableText(answer, style: AppText.body),
      if (fileInfo != null) ...[
        const SizedBox(height: AppSpacing.s12),
        ListGroup(children: [
          ListRow(
            leading: const Icon(Icons.insert_drive_file_outlined),
            leadingTone: Tone.secondary,
            title: Text(fileInfo['filename']?.toString() ?? '', overflow: TextOverflow.ellipsis),
            subtitle: Text(formatFileSize(fileInfo['sizeBytes']), style: AppText.dataCaption),
          ),
        ]),
      ],
      const SizedBox(height: AppSpacing.section),
      const SectionHeader(title: 'Nilai'),
      if (grade == null)
        Text('Belum dinilai.', style: AppText.body.copyWith(color: AppColors.inkMuted))
      else
        AppCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(formatScore(grade['score']), style: AppText.display),
          Text('dari 100', style: AppText.caption),
          if ((grade['comment']?.toString() ?? '').isNotEmpty) ...[
            const SizedBox(height: AppSpacing.s12),
            Text(grade['comment'].toString(), style: AppText.body),
          ],
        ])),
    ];
  }

  /// Isian jawaban teks + file opsional, lalu ke layar review.
  List<Widget> _answerForm() => [
    const SectionHeader(title: 'Kumpulkan Tugas'),
    TextField(
      key: const Key('answerField'),
      controller: answerController,
      minLines: 6,
      maxLines: null,
      maxLength: 20000,
      keyboardType: TextInputType.multiline,
      decoration: const InputDecoration(hintText: 'Ketik jawaban Anda di sini (opsional bila melampirkan file)', alignLabelWithHint: true),
    ),
    const SizedBox(height: AppSpacing.s12),
    AppCard(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text('File (opsional) · PDF, DOCX, PPTX, atau ZIP · maksimal 10 MB', style: AppText.caption),
      const SizedBox(height: AppSpacing.s12),
      if (file != null) ...[
        Row(children: [
          const Icon(Icons.description_outlined, color: AppColors.inkMuted, size: 20),
          const SizedBox(width: AppSpacing.s8),
          Expanded(child: Text(file!.name, style: AppText.bodyMedium, overflow: TextOverflow.ellipsis)),
          IconButton(tooltip: 'Hapus file', icon: const Icon(Icons.close_rounded), onPressed: () => setState(() => file = null)),
        ]),
        const SizedBox(height: AppSpacing.s8),
      ],
      SecondaryButton(label: file == null ? 'Pilih File' : 'Ganti File', icon: Icons.attach_file_rounded, onPressed: _pickFile),
    ])),
    if (error != null) ...[
      const SizedBox(height: AppSpacing.s12),
      StatusText(text: error!, icon: Icons.error_outline_rounded, color: AppColors.danger),
    ],
    const SizedBox(height: AppSpacing.s16),
    PrimaryButton(key: const Key('reviewButton'), label: 'Periksa & Kirim', icon: Icons.fact_check_outlined, onPressed: _canReview ? _review : null),
  ];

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
                  leading: const Icon(Icons.attach_file_rounded),
                  leadingTone: Tone.secondary,
                  title: Text(assignment!['attachment']['filename']?.toString() ?? '', overflow: TextOverflow.ellipsis),
                  subtitle: Text(formatFileSize(assignment!['attachment']['sizeBytes']), style: AppText.dataCaption),
                ),
              ]),
              const SizedBox(height: AppSpacing.s8),
              SecondaryButton(label: 'Unduh lampiran', icon: Icons.download_rounded, onPressed: downloading ? null : _openAttachment),
            ],
            const SizedBox(height: AppSpacing.section),
            Builder(builder: (_) {
              final submission = assignment!['submission'] is Map ? Map<String, dynamic>.from(assignment!['submission']) : null;
              final closed = parseDeadline(assignment!['deadline'])?.isBefore(DateTime.now()) ?? false;
              final List<Widget> children = submission != null
                ? _submitted(submission)
                : closed
                  ? [Text('Deadline sudah lewat; tugas tidak dapat dikumpulkan.', style: AppText.body.copyWith(color: AppColors.inkMuted))]
                  : _answerForm();
              return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children);
            }),
            // Riwayat berversi hanya ada pada data sebelum Fase 2A.
            if (history.length > 1) ...[
              const SizedBox(height: AppSpacing.section),
              const SectionHeader(title: 'Riwayat Pengumpulan'),
              ListGroup(children: [
                for (final item in history)
                  Builder(builder: (_) {
                    final row = Map<String, dynamic>.from(item);
                    return ListRow(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      leading: const Icon(Icons.insert_drive_file_outlined),
                      title: Text(row['originalFilename']?.toString() ?? 'Jawaban teks', style: AppText.bodyMedium, overflow: TextOverflow.ellipsis),
                      subtitle: Text(formatDateTime(parseDeadline(row['submittedAt'])), style: AppText.dataCaption),
                    );
                  }),
              ]),
            ],
          ]),
  );
}
