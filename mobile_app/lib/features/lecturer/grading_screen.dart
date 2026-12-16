import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import '../../core/widgets/tonal_icon.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';
import '../../core/api_client.dart';
import '../../core/formatters.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/error_state.dart';
import '../../core/widgets/key_value.dart';
import '../../core/widgets/list_group.dart';
import '../../core/widgets/primary_button.dart';
import '../../core/widgets/section_header.dart';
import '../../core/widgets/skeleton_box.dart';
import '../../core/widgets/status_text.dart';
import '../../services/lecturer_service.dart';

/// Penilaian satu mahasiswa: baca jawaban teks, buka file, lalu isi skor 0–100 dan komentar.
class GradingScreen extends StatefulWidget {
  final String assignmentId;
  final String studentId;
  // Dapat diganti saat pengujian.
  final LecturerService? service;
  const GradingScreen({super.key, required this.assignmentId, required this.studentId, this.service});
  @override
  State<GradingScreen> createState() => _GradingScreenState();
}

class _GradingScreenState extends State<GradingScreen> {
  late final service = widget.service ?? LecturerService();
  final scoreController = TextEditingController();
  final commentController = TextEditingController();
  bool loading = true;
  bool saving = false;
  String? error;
  String? formError;
  Map<String, dynamic>? data;

  @override
  void initState() { super.initState(); _load(); }

  @override
  void dispose() { scoreController.dispose(); commentController.dispose(); super.dispose(); }

  Future<void> _load() async {
    setState(() { loading = true; error = null; });
    try {
      data = await service.getStudentSubmission(widget.assignmentId, widget.studentId);
      final grade = data!['grade'];
      if (grade is Map) {
        scoreController.text = formatScore(grade['score']);
        commentController.text = grade['comment']?.toString() ?? '';
      }
    } on DioException catch (e) { error = ApiClient.mapError(e); }
    finally { if (mounted) setState(() => loading = false); }
  }

  Future<void> _openFile(String submissionId) async {
    try {
      final downloaded = await service.downloadSubmission(submissionId);
      final directory = await getApplicationDocumentsDirectory();
      final file = File('${directory.path}/${downloaded['filename']}');
      await file.writeAsBytes(List<int>.from(downloaded['bytes']));
      await OpenFilex.open(file.path);
    } on DioException catch (e) { setState(() => formError = ApiClient.mapError(e)); }
    catch (_) { setState(() => formError = 'File tidak dapat dibuka.'); }
  }

  Future<void> _save() async {
    final score = parseScore(scoreController.text);
    if (score == null) {
      setState(() => formError = 'Skor harus 0–100 dengan maksimal satu desimal.');
      return;
    }
    final comment = commentController.text.trim();
    setState(() { saving = true; formError = null; });
    try {
      await service.saveGrade(widget.assignmentId, widget.studentId, score, comment.isEmpty ? null : comment);
      if (mounted) await Navigator.of(context).maybePop(true);
    } on DioException catch (e) { if (mounted) setState(() => formError = ApiClient.mapError(e)); }
    finally { if (mounted) setState(() => saving = false); }
  }

  @override
  Widget build(BuildContext context) {
    Widget body;
    if (loading) {
      body = const Padding(padding: EdgeInsets.all(AppSpacing.gutter), child: SkeletonCard());
    } else if (error != null) {
      body = ErrorState(message: error!, onRetry: _load);
    } else {
      final student = Map<String, dynamic>.from(data!['student'] as Map? ?? {});
      final submission = data!['submission'] is Map ? Map<String, dynamic>.from(data!['submission']) : null;
      final file = submission?['file'] is Map ? Map<String, dynamic>.from(submission!['file']) : null;
      final answer = submission?['answerText']?.toString() ?? '';
      body = ListView(padding: const EdgeInsets.fromLTRB(AppSpacing.gutter, AppSpacing.s8, AppSpacing.gutter, AppSpacing.s32), children: [
        Text(student['name']?.toString() ?? '', style: AppText.title),
        const SizedBox(height: AppSpacing.s4),
        Text('NIM ${student['nim'] ?? ''}', style: AppText.dataCaption),
        const SizedBox(height: AppSpacing.s16),
        KeyValue(
          label: 'Dikumpulkan',
          value: submission == null ? 'Belum mengumpulkan' : formatDateTime(parseDeadline(submission['submittedAt'])),
          isData: submission != null,
        ),
        const SizedBox(height: AppSpacing.section),
        const SectionHeader(title: 'Jawaban'),
        if (answer.isEmpty)
          Text(submission == null ? 'Tidak ada jawaban.' : 'Tidak ada jawaban teks.', style: AppText.body.copyWith(color: AppColors.inkMuted))
        else
          SelectableText(answer, style: AppText.body),
        if (file != null) ...[
          const SizedBox(height: AppSpacing.s16),
          ListGroup(children: [
            ListRow(
              onTap: () => _openFile(submission!['id'].toString()),
              leading: const Icon(Icons.insert_drive_file_outlined),
              leadingTone: Tone.secondary,
              title: Text(file['filename']?.toString() ?? '', overflow: TextOverflow.ellipsis),
              subtitle: Text(formatFileSize(file['sizeBytes']), style: AppText.dataCaption),
              trailing: const Icon(Icons.download_rounded, color: AppColors.inkMuted, size: 20, semanticLabel: 'Buka file'),
            ),
          ]),
        ],
        const SizedBox(height: AppSpacing.section),
        const SectionHeader(title: 'Nilai'),
        TextField(
          key: const Key('scoreField'),
          controller: scoreController,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(labelText: 'Skor (0–100)', hintText: 'Mis. 87,5'),
        ),
        const SizedBox(height: AppSpacing.s16),
        TextField(
          key: const Key('commentField'),
          controller: commentController,
          minLines: 3,
          maxLines: null,
          maxLength: 2000,
          decoration: const InputDecoration(labelText: 'Komentar (opsional)', alignLabelWithHint: true),
        ),
        if (formError != null) ...[
          const SizedBox(height: AppSpacing.s8),
          StatusText(text: formError!, icon: Icons.error_outline_rounded, color: AppColors.danger),
        ],
        const SizedBox(height: AppSpacing.s16),
        PrimaryButton(label: 'Simpan nilai', icon: Icons.check_rounded, loading: saving, onPressed: saving ? null : _save),
      ]);
    }
    return Scaffold(appBar: AppBar(title: const Text('Penilaian')), body: body);
  }
}
