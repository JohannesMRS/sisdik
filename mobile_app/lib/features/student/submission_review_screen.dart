import 'dart:io';
import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';
import '../../core/api_client.dart';
import '../../core/formatters.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/primary_button.dart';
import '../../core/widgets/secondary_button.dart';
import '../../core/widgets/section_header.dart';
import '../../core/widgets/status_text.dart';
import '../../services/student_service.dart';

/// Pembuka file lokal yang dapat diganti saat pengujian.
typedef LocalFileOpener = Future<void> Function(PlatformFile file);

Future<void> _openLocal(PlatformFile file) async {
  final localPath = file.path;
  if (localPath != null) {
    await OpenFilex.open(localPath);
    return;
  }
  final directory = await getTemporaryDirectory();
  final copy = File('${directory.path}/${file.name}');
  await copy.writeAsBytes(await file.readAsBytes());
  await OpenFilex.open(copy.path);
}

/// Langkah review sebelum pengumpulan final: baca ulang jawaban, buka file (wajib bila ada), centang konfirmasi.
/// Mengembalikan `true` lewat Navigator bila terkirim.
class SubmissionReviewScreen extends StatefulWidget {
  final String assignmentId;
  final String? answerText;
  final PlatformFile? file;
  final StudentService? service;
  final LocalFileOpener? openFile;
  const SubmissionReviewScreen({super.key, required this.assignmentId, this.answerText, this.file, this.service, this.openFile});
  @override
  State<SubmissionReviewScreen> createState() => _SubmissionReviewScreenState();
}

class _SubmissionReviewScreenState extends State<SubmissionReviewScreen> {
  late final service = widget.service ?? StudentService();
  late final openFile = widget.openFile ?? _openLocal;
  bool fileOpened = false;
  bool confirmed = false;
  bool sending = false;
  double progress = 0;
  String? error;

  String get _answer => widget.answerText?.trim() ?? '';
  bool get _ready => confirmed && (widget.file == null || fileOpened) && !sending;

  Future<void> _open() async {
    try {
      await openFile(widget.file!);
      if (mounted) setState(() { fileOpened = true; error = null; });
    } catch (_) {
      if (mounted) setState(() => error = 'File tidak dapat dibuka.');
    }
  }

  Future<void> _send() async {
    if (!_ready) return;
    setState(() { sending = true; progress = 0; error = null; });
    try {
      await service.submit(widget.assignmentId, answerText: _answer.isEmpty ? null : widget.answerText, file: widget.file, onProgress: (sent, total) {
        if (total > 0 && mounted) setState(() => progress = sent / total);
      });
      if (mounted) await Navigator.of(context).maybePop(true);
    } on DioException catch (e) {
      if (mounted) setState(() { error = ApiClient.mapError(e); sending = false; });
    } catch (_) {
      if (mounted) setState(() { error = 'File tidak dapat dibaca.'; sending = false; });
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Periksa sebelum mengirim')),
    body: ListView(padding: const EdgeInsets.fromLTRB(AppSpacing.gutter, AppSpacing.s8, AppSpacing.gutter, AppSpacing.s32), children: [
      const StatusText(
        text: 'Pengumpulan hanya bisa dilakukan satu kali. Periksa jawaban Anda.',
        icon: Icons.info_outline_rounded,
        color: AppColors.amber,
      ),
      const SizedBox(height: AppSpacing.s16),
      const SectionHeader(title: 'Jawaban'),
      if (_answer.isEmpty)
        Text('Tidak ada jawaban teks.', style: AppText.body.copyWith(color: AppColors.inkMuted))
      else
        SelectableText(widget.answerText!, style: AppText.body),
      if (widget.file != null) ...[
        const SizedBox(height: AppSpacing.section),
        const SectionHeader(title: 'File'),
        AppCard(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            const Icon(Icons.description_outlined, color: AppColors.inkMuted, size: 20),
            const SizedBox(width: AppSpacing.s8),
            Expanded(child: Text(widget.file!.name, style: AppText.bodyMedium, overflow: TextOverflow.ellipsis)),
            const SizedBox(width: AppSpacing.s8),
            Text(formatFileSize(widget.file!.lengthSync()), style: AppText.dataCaption),
          ]),
          const SizedBox(height: AppSpacing.s12),
          SecondaryButton(label: 'Buka file', icon: Icons.open_in_new_rounded, onPressed: sending ? null : _open),
          const SizedBox(height: AppSpacing.s4),
          fileOpened
            ? const StatusText(text: 'File sudah dibuka', icon: Icons.check_circle_outline_rounded, color: AppColors.success)
            : Text('Buka file untuk memastikan isinya benar.', style: AppText.caption),
        ])),
      ],
      const SizedBox(height: AppSpacing.section),
      CheckboxListTile(
        key: const Key('confirmCheck'),
        value: confirmed,
        contentPadding: EdgeInsets.zero,
        controlAffinity: ListTileControlAffinity.leading,
        onChanged: sending ? null : (value) => setState(() => confirmed = value ?? false),
        title: const Text('Saya sudah memeriksa jawaban dan paham pengumpulan hanya bisa dilakukan satu kali.'),
      ),
      if (error != null) ...[
        const SizedBox(height: AppSpacing.s8),
        StatusText(text: error!, icon: Icons.error_outline_rounded, color: AppColors.danger),
      ],
      if (sending) ...[
        const SizedBox(height: AppSpacing.s12),
        ClipRRect(borderRadius: BorderRadius.circular(2), child: LinearProgressIndicator(value: progress, minHeight: 4)),
      ],
      const SizedBox(height: AppSpacing.s16),
      PrimaryButton(key: const Key('finalSubmit'), label: 'Kirim final', icon: Icons.send_rounded, loading: sending, onPressed: _ready ? _send : null),
      const SizedBox(height: AppSpacing.s8),
      SecondaryButton(label: 'Ubah', icon: Icons.edit_outlined, onPressed: sending ? null : () => Navigator.of(context).maybePop(false)),
    ]),
  );
}
