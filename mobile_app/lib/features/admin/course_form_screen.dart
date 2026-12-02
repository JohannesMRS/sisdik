import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import '../../core/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/status_text.dart';
import '../../core/validators.dart';
import '../../core/widgets/app_text_field.dart';
import '../../core/widgets/error_state.dart';
import '../../core/widgets/primary_button.dart';
import '../../core/widgets/skeleton_box.dart';
import '../../services/admin_service.dart';
import 'admin_widgets.dart';

/// Nilai dropdown untuk MK Umum (dikirim ke API sebagai `null`).
const generalProgramValue = '';

/// Form tambah (tanpa `courseId`) atau edit mata kuliah.
class CourseFormScreen extends StatefulWidget {
  final String? courseId;
  final AdminService? service;
  const CourseFormScreen({super.key, this.courseId, this.service});
  @override
  State<CourseFormScreen> createState() => _CourseFormScreenState();
}

class _CourseFormScreenState extends State<CourseFormScreen> {
  late final service = widget.service ?? AdminService();
  bool get isEdit => widget.courseId != null;
  final code = TextEditingController();
  final name = TextEditingController();
  int credits = 3;
  int semester = 1;
  String programValue = generalProgramValue;
  bool locked = false;
  List<dynamic> programs = [];
  bool loading = true;
  bool saving = false;
  String? loadError;
  String? serverError;
  Map<String, String?> errors = {};

  @override
  void initState() { super.initState(); _load(); }

  @override
  void dispose() { code.dispose(); name.dispose(); super.dispose(); }

  Future<void> _load() async {
    setState(() { loading = true; loadError = null; });
    try {
      programs = await service.getStudyPrograms();
      if (isEdit) {
        final course = await service.getCourse(widget.courseId!);
        code.text = course['code']?.toString() ?? '';
        name.text = course['name']?.toString() ?? '';
        credits = (course['credits'] as num?)?.toInt() ?? 3;
        semester = (course['semester'] as num?)?.toInt() ?? 1;
        programValue = course['studyProgram'] is Map ? course['studyProgram']['id'].toString() : generalProgramValue;
        locked = course['locked'] == true;
      }
    } on DioException catch (e) {
      loadError = ApiClient.mapError(e);
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> _save() async {
    setState(() {
      serverError = null;
      errors = {'code': validateRequiredText(code.text, 'Kode MK'), 'name': validateRequiredText(name.text, 'Nama MK')};
    });
    if (errors.values.any((value) => value != null)) return;
    final body = {
      'code': code.text.trim(),
      'name': name.text.trim(),
      'credits': credits,
      'semester': semester,
      'studyProgramId': programValue == generalProgramValue ? null : programValue,
    };
    setState(() => saving = true);
    try {
      if (isEdit) {
        await service.updateCourse(widget.courseId!, body);
      } else {
        await service.createCourse(body);
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Mata kuliah disimpan.')));
      Navigator.of(context).maybePop();
    } on DioException catch (e) {
      serverError = ApiClient.mapError(e);
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  Widget _label(String text) => Padding(
    padding: const EdgeInsets.only(bottom: AppSpacing.s8),
    child: Text(text, style: AppText.label),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(isEdit ? 'Edit Mata Kuliah' : 'Tambah Mata Kuliah')),
    body: loading
        ? ListView(padding: const EdgeInsets.all(AppSpacing.gutter), children: const [SkeletonCard()])
        : loadError != null
        ? ErrorState(message: loadError!, onRetry: _load)
        : ListView(
            padding: const EdgeInsets.all(AppSpacing.gutter),
            children: [
              AppTextField(label: 'Kode', controller: code, errorText: errors['code'], hintText: 'mis. IF301', monospace: true),
              const SizedBox(height: AppSpacing.s20),
              AppTextField(label: 'Nama', controller: name, errorText: errors['name']),
              const SizedBox(height: AppSpacing.s20),
              _label('SKS'),
              DropdownButtonFormField<int>(
                style: AppText.body,
                initialValue: credits,
                items: [for (var value = 1; value <= 6; value++) DropdownMenuItem(value: value, child: Text('$value SKS'))],
                onChanged: (value) => setState(() => credits = value ?? credits),
              ),
              const SizedBox(height: AppSpacing.s20),
              _label('Semester'),
              DropdownButtonFormField<int>(
                style: AppText.body,
                key: const Key('semesterField'),
                initialValue: semester,
                items: [for (var value = 1; value <= 8; value++) DropdownMenuItem(value: value, child: Text('Semester $value'))],
                // Terkunci bila MK sudah diambil mahasiswa atau punya tugas.
                onChanged: locked ? null : (value) => setState(() => semester = value ?? semester),
              ),
              const SizedBox(height: AppSpacing.s20),
              _label('Program studi'),
              DropdownButtonFormField<String>(
                style: AppText.body,
                key: const Key('courseProgramField'),
                initialValue: programValue,
                isExpanded: true,
                items: [
                  const DropdownMenuItem(value: generalProgramValue, child: Text('Umum (semua prodi)')),
                  for (final program in programs)
                    DropdownMenuItem(
                      value: program['id'].toString(),
                      child: Text(program['name'].toString(), overflow: TextOverflow.ellipsis),
                    ),
                ],
                onChanged: locked ? null : (value) => setState(() => programValue = value ?? programValue),
              ),
              const SizedBox(height: AppSpacing.s8),
              // Keterangan tepat di bawah field terkait; ikon gembok bila terkunci.
              locked
                  ? const StatusText(text: 'Semester dan prodi terkunci karena MK sudah dipakai.', icon: Icons.lock_outline_rounded, color: AppColors.inkMuted)
                  : Text('Pilih "Umum (semua prodi)" untuk MK seperti Pancasila.', style: AppText.caption),
              const SizedBox(height: AppSpacing.s24),
              FormErrorText(message: serverError),
              PrimaryButton(label: 'Simpan', loading: saving, onPressed: _save),
            ],
          ),
  );
}
