import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../core/api_client.dart';
import '../../core/widgets/app_text_field.dart';
import '../../core/widgets/primary_button.dart';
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
      : ListView(padding: const EdgeInsets.all(16), children: [
      AppTextField(label: 'Judul', controller: titleController),
      const SizedBox(height: 16),
      AppTextField(label: 'Deskripsi', controller: descriptionController),
      const SizedBox(height: 16),
      OutlinedButton(onPressed: _pickDeadline, child: Text(deadline == null ? 'Pilih Deadline' : formatDateTime(deadline))),
      if (error != null) ...[const SizedBox(height: 12), Text(error!, style: const TextStyle(color: Color(0xFFDC2626)))],
      const SizedBox(height: 24),
      PrimaryButton(label: 'Simpan', loading: loading, onPressed: loading ? null : _save),
    ]),
  );
}
