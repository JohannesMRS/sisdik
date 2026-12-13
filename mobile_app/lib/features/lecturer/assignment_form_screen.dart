import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../core/api_client.dart';
import '../../core/widgets/app_text_field.dart';
import '../../core/widgets/primary_button.dart';
import '../../core/widgets/secondary_button.dart';
import '../../core/widgets/status_text.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/skeleton_box.dart';
import '../../services/lecturer_service.dart';
import '../../core/validators.dart';
import '../../core/formatters.dart';

/// Pemilih file yang dapat diganti saat pengujian; menerima daftar ekstensi yang diizinkan.
typedef AttachmentPicker = Future<PlatformFile?> Function(List<String> allowedExtensions);

Future<PlatformFile?> _defaultPicker(List<String> allowedExtensions) async {
  final picked = await FilePicker.pickFile(type: FileType.custom, allowedExtensions: allowedExtensions);
  return picked;
}

const attachmentExtensions = ['pdf', 'docx', 'pptx'];
const maxDescriptionLength = 20000;

class LecturerAssignmentFormScreen extends StatefulWidget {
  /// Wajib saat membuat tugas baru; mode ubah cukup [assignmentId].
  final String? classId;
  final String? assignmentId;
  final LecturerService? service;
  final AttachmentPicker? pickFile;
  final DateTime? initialDeadline;
  const LecturerAssignmentFormScreen({super.key, this.classId, this.assignmentId, this.service, this.pickFile, this.initialDeadline});
  @override
  State<LecturerAssignmentFormScreen> createState() => _LecturerAssignmentFormScreenState();
}

class _LecturerAssignmentFormScreenState extends State<LecturerAssignmentFormScreen> {
  late final service = widget.service ?? LecturerService();
  late final pickFile = widget.pickFile ?? _defaultPicker;
  final titleController = TextEditingController();
  final descriptionController = TextEditingController();
  late DateTime? deadline = widget.initialDeadline;
  // Lampiran tersimpan di server (nama), file baru yang dipilih, dan penanda hapus.
  String? existingAttachment;
  PlatformFile? newAttachment;
  bool removeAttachment = false;
  bool loading = false;
  String? error;

  @override
  void dispose() { titleController.dispose(); descriptionController.dispose(); super.dispose(); }

  @override
  void initState() {
    super.initState();
    if (widget.assignmentId != null) _loadAssignment();
  }

  Future<void> _loadAssignment() async {
    setState(() { loading = true; error = null; });
    try {
      final data = await service.getSubmissions(widget.assignmentId!);
      final assignment = Map<String, dynamic>.from(data['assignment']);
      titleController.text = assignment['title']?.toString() ?? '';
      descriptionController.text = assignment['description']?.toString() ?? '';
      deadline = parseDeadline(assignment['deadline']);
      final attachment = assignment['attachment'];
      existingAttachment = attachment is Map ? attachment['filename']?.toString() : null;
    } on DioException catch (e) {
      error = ApiClient.mapError(e);
    } catch (_) {
      error = 'Terjadi kesalahan. Coba lagi.';
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> _pickDeadline() async {
    final date = await showDatePicker(context: context, firstDate: DateTime.now(), lastDate: DateTime.now().add(const Duration(days: 365)), initialDate: deadline ?? DateTime.now().add(const Duration(days: 1)));
    if (date == null || !mounted) return;
    final time = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(deadline ?? DateTime.now().add(const Duration(hours: 1))));
    if (time == null || !mounted) return;
    setState(() => deadline = DateTime(date.year, date.month, date.day, time.hour, time.minute));
  }

  Future<void> _pickAttachment() async {
    final picked = await pickFile(attachmentExtensions);
    if (picked == null || !mounted) return;
    setState(() { newAttachment = picked; removeAttachment = false; });
  }

  void _clearAttachment() => setState(() {
    newAttachment = null;
    if (existingAttachment != null) removeAttachment = true;
  });

  Future<void> _save() async {
    final invalid = validateAssignmentForm(titleController.text, deadline);
    if (invalid != null) { setState(() => error = invalid); return; }
    if (descriptionController.text.length > maxDescriptionLength) {
      setState(() => error = 'Soal maksimal $maxDescriptionLength karakter.');
      return;
    }
    setState(() { loading = true; error = null; });
    String? assignmentId = widget.assignmentId;
    try {
      if (assignmentId == null) {
        final created = await service.createAssignment(widget.classId!, titleController.text.trim(), descriptionController.text.trim(), deadline!);
        assignmentId = created['id'].toString();
      } else {
        await service.updateAssignment(assignmentId, titleController.text.trim(), descriptionController.text.trim(), deadline!);
      }
    } on DioException catch (e) { if (mounted) setState(() { error = ApiClient.mapError(e); loading = false; }); return; }
    catch (_) { if (mounted) setState(() { error = 'Terjadi kesalahan. Coba lagi.'; loading = false; }); return; }
    // Tugas sudah tersimpan; kegagalan lampiran tidak membatalkannya, tetapi pesannya ditampilkan.
    try {
      if (newAttachment != null) {
        await service.uploadAttachment(assignmentId, newAttachment!);
      } else if (removeAttachment) {
        await service.removeAttachment(assignmentId);
      }
      if (mounted) context.pop();
    } on DioException catch (e) {
      if (mounted) setState(() => error = 'Tugas tersimpan, tetapi lampiran gagal: ${ApiClient.mapError(e)}');
    } catch (_) {
      if (mounted) setState(() => error = 'Tugas tersimpan, tetapi lampiran gagal diproses.');
    } finally { if (mounted) setState(() => loading = false); }
  }

  Widget _attachmentField() {
    final name = newAttachment?.name ?? (removeAttachment ? null : existingAttachment);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text('Lampiran (opsional)', style: AppText.label),
      const SizedBox(height: AppSpacing.s8),
      if (name != null)
        InputDecorator(
          decoration: InputDecoration(
            prefixIcon: const Icon(Icons.attach_file_rounded),
            suffixIcon: IconButton(tooltip: 'Hapus lampiran', icon: const Icon(Icons.close_rounded), onPressed: loading ? null : _clearAttachment),
          ),
          child: Text(name, overflow: TextOverflow.ellipsis),
        )
      else
        SecondaryButton(key: const Key('pickAttachment'), label: 'Pilih file (PDF, DOCX, PPTX)', icon: Icons.upload_file_rounded, onPressed: loading ? null : _pickAttachment),
      if (name != null) ...[
        const SizedBox(height: AppSpacing.s8),
        TextButton.icon(key: const Key('pickAttachment'), onPressed: loading ? null : _pickAttachment, icon: const Icon(Icons.swap_horiz_rounded), label: const Text('Ganti file')),
      ],
      const SizedBox(height: AppSpacing.s4),
      Text('Maksimal 10 MB, satu file per tugas.', style: AppText.caption),
    ]);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(widget.assignmentId == null ? 'Buat Tugas' : 'Ubah Tugas')),
    body: loading && widget.assignmentId != null
      // Skeleton berbentuk form saat data tugas dimuat (mode ubah).
      ? ListView(padding: const EdgeInsets.all(AppSpacing.gutter), children: const [
          SkeletonBox(width: 60, height: 14), SizedBox(height: AppSpacing.s8), SkeletonBox(width: double.infinity, height: 52),
          SizedBox(height: AppSpacing.s20),
          SkeletonBox(width: 90, height: 14), SizedBox(height: AppSpacing.s8), SkeletonBox(width: double.infinity, height: 52),
          SizedBox(height: AppSpacing.s20),
          SkeletonBox(width: 80, height: 14), SizedBox(height: AppSpacing.s8), SkeletonBox(width: double.infinity, height: 52),
        ])
      : SafeArea(
          child: ListView(padding: const EdgeInsets.all(AppSpacing.gutter), children: [
            AppTextField(key: const Key('assignmentTitle'), label: 'Judul', controller: titleController, prefixIcon: Icons.title_rounded, hintText: 'Mis. Tugas 1: Layout Mobile'),
            const SizedBox(height: AppSpacing.s20),
            Text('Soal / instruksi', style: AppText.label),
            const SizedBox(height: AppSpacing.s8),
            TextField(
              key: const Key('assignmentDescription'),
              controller: descriptionController,
              minLines: 6,
              maxLines: null,
              keyboardType: TextInputType.multiline,
              maxLength: maxDescriptionLength,
              decoration: const InputDecoration(hintText: 'Tulis soal essay atau petunjuk pengerjaan (opsional)', alignLabelWithHint: true),
            ),
            const SizedBox(height: AppSpacing.s20),
            _attachmentField(),
            const SizedBox(height: AppSpacing.s20),
            Text('Deadline', style: AppText.label),
            const SizedBox(height: AppSpacing.s8),
            // Field baca-saja bergaya input; ketuk untuk memilih tanggal lalu jam.
            Semantics(
              button: true,
              child: InkWell(
                onTap: _pickDeadline,
                borderRadius: BorderRadius.circular(AppRadius.md),
                child: InputDecorator(
                  decoration: const InputDecoration(suffixIcon: Icon(Icons.event_outlined)),
                  child: Text(
                    deadline == null ? 'Pilih Deadline' : formatDateTime(deadline),
                    style: deadline == null ? AppText.body.copyWith(color: AppColors.inkMuted) : AppText.data.copyWith(fontSize: 16, height: 24 / 16),
                  ),
                ),
              ),
            ),
            if (error != null) ...[
              const SizedBox(height: AppSpacing.s12),
              StatusText(text: error!, icon: Icons.error_outline_rounded, color: AppColors.danger),
            ],
            const SizedBox(height: AppSpacing.s24),
            PrimaryButton(label: 'Simpan', icon: Icons.check_rounded, loading: loading, onPressed: loading ? null : _save),
          ]),
        ),
  );
}
