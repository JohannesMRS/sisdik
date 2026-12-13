import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import '../../core/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_text_field.dart';
import '../../core/widgets/error_state.dart';
import '../../core/widgets/primary_button.dart';
import '../../core/widgets/skeleton_box.dart';
import '../../services/admin_service.dart';
import 'admin_widgets.dart';

/// Form tambah/edit rombel: prodi (admin jurusan), angkatan, kelas (A, B, …), dan dosen wali.
/// Prodi dan angkatan tidak bisa diubah setelah dibuat.
class ClassGroupFormScreen extends StatefulWidget {
  final String? groupId;
  final AdminService? service;
  const ClassGroupFormScreen({super.key, this.groupId, this.service});
  @override
  State<ClassGroupFormScreen> createState() => _ClassGroupFormScreenState();
}

class _ClassGroupFormScreenState extends State<ClassGroupFormScreen> {
  late final service = widget.service ?? AdminService();
  bool get isEdit => widget.groupId != null;
  final cohort = TextEditingController();
  final section = TextEditingController();
  String? programId;
  String? advisorId;
  List<dynamic> programs = [];
  List<dynamic> lecturers = [];
  bool isDepartment = true;
  bool loading = true;
  bool started = false;
  bool saving = false;
  String? loadError;
  String? serverError;
  Map<String, String?> errors = {};

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!started) {
      started = true;
      isDepartment = AdminScopeInfo.of(context).isDepartment;
      _load();
    }
  }

  @override
  void dispose() { cohort.dispose(); section.dispose(); super.dispose(); }

  Future<void> _load() async {
    setState(() { loading = true; loadError = null; });
    try {
      lecturers = await service.getLecturers();
      if (isDepartment && !isEdit) programs = await service.getStudyPrograms();
      if (isEdit) {
        final group = await service.getClassGroup(widget.groupId!);
        cohort.text = group['cohortYear']?.toString() ?? '';
        section.text = group['section']?.toString() ?? '';
        advisorId = group['advisor'] is Map ? group['advisor']['id']?.toString() : null;
      }
    } on DioException catch (e) {
      loadError = ApiClient.mapError(e);
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> _save() async {
    final year = int.tryParse(cohort.text.trim());
    final letters = section.text.trim().toUpperCase();
    setState(() {
      serverError = null;
      errors = {
        'cohort': !isEdit && (year == null || year < 2000 || year > 2100) ? 'Isi tahun angkatan, mis. 2025.' : null,
        'section': RegExp(r'^[A-Z]{1,3}$').hasMatch(letters) ? null : 'Kelas 1–3 huruf, mis. A.',
        'program': isDepartment && !isEdit && programId == null ? 'Program studi wajib dipilih.' : null,
      };
    });
    if (errors.values.any((value) => value != null)) return;
    setState(() => saving = true);
    try {
      if (isEdit) {
        await service.updateClassGroup(widget.groupId!, {'section': letters, 'advisorLecturerId': advisorId});
      } else {
        await service.createClassGroup({
          'cohortYear': year,
          'section': letters,
          'advisorLecturerId': advisorId,
          if (isDepartment) 'studyProgramId': programId,
        });
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Rombel disimpan.')));
      Navigator.of(context).maybePop();
    } on DioException catch (e) {
      serverError = ApiClient.mapError(e);
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  Widget _label(String text) => Padding(padding: const EdgeInsets.only(bottom: AppSpacing.s8), child: Text(text, style: AppText.label));

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(isEdit ? 'Edit Rombel' : 'Tambah Rombel')),
    body: loading
        ? ListView(padding: const EdgeInsets.all(AppSpacing.gutter), children: const [SkeletonCard()])
        : loadError != null
        ? ErrorState(message: loadError!, onRetry: _load)
        : ListView(
            padding: const EdgeInsets.all(AppSpacing.gutter),
            children: [
              if (isDepartment && !isEdit) ...[
                _label('Program studi'),
                DropdownButtonFormField<String>(
                  style: AppText.body,
                  initialValue: programId,
                  isExpanded: true,
                  decoration: InputDecoration(errorText: errors['program'], hintText: 'Pilih program studi'),
                  items: [for (final program in programs) DropdownMenuItem(value: program['id'].toString(), child: Text(program['name'].toString()))],
                  onChanged: (value) => setState(() => programId = value),
                ),
                const SizedBox(height: AppSpacing.s20),
              ],
              if (!isEdit) ...[
                AppTextField(label: 'Angkatan', controller: cohort, errorText: errors['cohort'], hintText: 'mis. 2025', keyboardType: TextInputType.number, monospace: true),
                const SizedBox(height: AppSpacing.s20),
              ],
              AppTextField(label: 'Kelas', controller: section, errorText: errors['section'], hintText: 'mis. A', monospace: true),
              const SizedBox(height: AppSpacing.s20),
              _label('Dosen wali'),
              DropdownButtonFormField<String?>(
                style: AppText.body,
                initialValue: advisorId,
                isExpanded: true,
                items: [
                  const DropdownMenuItem<String?>(value: null, child: Text('Tanpa dosen wali')),
                  for (final lecturer in lecturers)
                    if (lecturer['isActive'] != false)
                      DropdownMenuItem<String?>(value: lecturer['id'].toString(), child: Text(lecturer['name'].toString(), overflow: TextOverflow.ellipsis)),
                ],
                onChanged: (value) => setState(() => advisorId = value),
              ),
              const SizedBox(height: AppSpacing.s20),
              FormErrorText(message: serverError),
              PrimaryButton(label: 'Simpan', loading: saving, onPressed: _save),
            ],
          ),
  );
}
