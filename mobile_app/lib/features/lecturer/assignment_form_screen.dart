import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../core/api_client.dart';
import '../../core/widgets/app_text_field.dart';
import '../../core/widgets/primary_button.dart';
import '../../core/widgets/status_text.dart';
import '../../core/widgets/app_card.dart';
import '../../core/theme/app_theme.dart';
import '../../services/lecturer_service.dart';
import '../../core/validators.dart';
import '../../core/formatters.dart';

class LecturerAssignmentFormScreen extends StatefulWidget {
  final String courseId;
  final String? assignmentId;
  const LecturerAssignmentFormScreen({super.key, required this.courseId, this.assignmentId});
  @override
  State<LecturerAssignmentFormScreen> createState() => _LecturerAssignmentFormScreenState();
}

class _LecturerAssignmentFormScreenState extends State<LecturerAssignmentFormScreen> {
  final service = LecturerService();
  final titleController = TextEditingController();
  final descriptionController = TextEditingController();
  DateTime? deadline;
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

  Future<void> _save() async {
    final invalid = validateAssignmentForm(titleController.text, deadline);
    if (invalid != null) { setState(() => error = invalid); return; }
    setState(() { loading = true; error = null; });
    try {
      if (widget.assignmentId == null) {
        await service.createAssignment(widget.courseId, titleController.text.trim(), descriptionController.text.trim(), deadline!);
      } else {
        await service.updateAssignment(widget.assignmentId!, titleController.text.trim(), descriptionController.text.trim(), deadline!);
      }
      if (mounted) context.pop();
    } on DioException catch (e) { error = ApiClient.mapError(e); }
    catch (_) { error = 'Terjadi kesalahan. Coba lagi.'; }
    finally { if (mounted) setState(() => loading = false); }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(widget.assignmentId == null ? 'Buat Tugas' : 'Ubah Tugas')),
    body: loading && widget.assignmentId != null
      ? const Center(child: CircularProgressIndicator())
      : SafeArea(
          child: ListView(padding: const EdgeInsets.all(AppSpacing.xl), children: [
            AppTextField(label: 'Judul', controller: titleController, prefixIcon: Icons.title_rounded, hintText: 'Mis. Tugas 1: Layout Mobile'),
            const SizedBox(height: AppSpacing.lg),
            AppTextField(label: 'Deskripsi', controller: descriptionController, prefixIcon: Icons.notes_rounded, hintText: 'Petunjuk pengerjaan (opsional)'),
            const SizedBox(height: AppSpacing.lg),
            Text('Deadline', style: AppText.bodyMedium),
            const SizedBox(height: AppSpacing.sm),
            AppCard(
              onTap: _pickDeadline,
              child: Row(children: [
                const Icon(Icons.event_rounded, color: AppColors.primary),
                const SizedBox(width: AppSpacing.md),
                Expanded(child: Text(deadline == null ? 'Pilih Deadline' : formatDateTime(deadline), style: AppText.bodyMedium.copyWith(color: deadline == null ? AppColors.textSecondary : AppColors.textPrimary))),
                const Icon(Icons.chevron_right_rounded, color: AppColors.textSecondary),
              ]),
            ),
            if (error != null) ...[
              const SizedBox(height: AppSpacing.md),
              StatusText(text: error!, icon: Icons.error_outline_rounded, color: AppColors.error),
            ],
            const SizedBox(height: AppSpacing.xl),
            PrimaryButton(label: 'Simpan', icon: Icons.check_rounded, loading: loading, onPressed: loading ? null : _save),
          ]),
        ),
  );
}
