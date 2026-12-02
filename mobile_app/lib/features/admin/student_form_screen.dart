import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import '../../core/api_client.dart';
import '../../core/formatters.dart';
import '../../core/theme/app_theme.dart';
import '../../core/validators.dart';
import '../../core/widgets/app_text_field.dart';
import '../../core/widgets/error_state.dart';
import '../../core/widgets/primary_button.dart';
import '../../core/widgets/skeleton_box.dart';
import '../../services/admin_service.dart';
import 'admin_widgets.dart';

/// Form tambah (tanpa `studentId`) atau edit mahasiswa: nama, NIM, prodi, IPK.
class StudentFormScreen extends StatefulWidget {
  final String? studentId;
  final AdminService? service;
  const StudentFormScreen({super.key, this.studentId, this.service});
  @override
  State<StudentFormScreen> createState() => _StudentFormScreenState();
}

class _StudentFormScreenState extends State<StudentFormScreen> {
  late final service = widget.service ?? AdminService();
  bool get isEdit => widget.studentId != null;
  final name = TextEditingController();
  final nim = TextEditingController();
  final gpa = TextEditingController(text: '0.00');
  String? programId;
  List<dynamic> programs = [];
  bool loading = true;
  bool saving = false;
  String? loadError;
  String? serverError;
  Map<String, String?> errors = {};

  @override
  void initState() { super.initState(); _load(); }

  @override
  void dispose() { name.dispose(); nim.dispose(); gpa.dispose(); super.dispose(); }

  Future<void> _load() async {
    setState(() { loading = true; loadError = null; });
    try {
      programs = await service.getStudyPrograms();
      if (isEdit) {
        final student = await service.getStudent(widget.studentId!);
        name.text = student['name']?.toString() ?? '';
        nim.text = student['nim']?.toString() ?? '';
        gpa.text = formatGpa(student['gpa']);
        programId = student['studyProgram'] is Map ? student['studyProgram']['id']?.toString() : null;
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
      errors = {
        'name': validateRequiredText(name.text, 'Nama'),
        'nim': validateRequiredText(nim.text, 'NIM'),
        'program': programId == null ? 'Program studi wajib dipilih.' : null,
        'gpa': validateGpa(gpa.text),
      };
    });
    if (errors.values.any((value) => value != null)) return;
    final body = {'fullName': name.text.trim(), 'nim': nim.text.trim(), 'studyProgramId': programId, 'gpa': parseGpa(gpa.text)};
    setState(() => saving = true);
    try {
      if (isEdit) {
        await service.updateStudent(widget.studentId!, body);
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Data mahasiswa disimpan.')));
        Navigator.of(context).maybePop();
      } else {
        await service.createStudent(body);
        if (!mounted) return;
        // Matikan indikator simpan sebelum dialog agar tombol tidak terus berputar.
        setState(() => saving = false);
        await showDialog<void>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: const Text('Berhasil'),
            content: const Text('Akun dibuat. Password awal = NIM.'),
            actions: [TextButton(onPressed: () => Navigator.of(dialogContext).pop(), child: const Text('OK'))],
          ),
        );
        if (mounted) Navigator.of(context).maybePop();
      }
    } on DioException catch (e) {
      serverError = ApiClient.mapError(e);
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(isEdit ? 'Edit Mahasiswa' : 'Tambah Mahasiswa')),
    body: loading
        ? ListView(padding: const EdgeInsets.all(AppSpacing.gutter), children: const [SkeletonCard()])
        : loadError != null
        ? ErrorState(message: loadError!, onRetry: _load)
        : ListView(
            padding: const EdgeInsets.all(AppSpacing.gutter),
            children: [
              AppTextField(label: 'Nama lengkap', controller: name, errorText: errors['name']),
              const SizedBox(height: AppSpacing.s20),
              AppTextField(label: 'NIM', controller: nim, errorText: errors['nim'], monospace: true),
              const SizedBox(height: AppSpacing.s20),
              Text('Program studi', style: AppText.label),
              const SizedBox(height: AppSpacing.s8),
              DropdownButtonFormField<String>(
                style: AppText.body,
                key: const Key('studyProgramField'),
                initialValue: programId,
                isExpanded: true,
                decoration: InputDecoration(errorText: errors['program'], hintText: 'Pilih program studi'),
                items: [
                  for (final program in programs)
                    DropdownMenuItem(
                      value: program['id'].toString(),
                      child: Text(program['name'].toString(), overflow: TextOverflow.ellipsis),
                    ),
                ],
                onChanged: (value) => setState(() => programId = value),
              ),
              const SizedBox(height: AppSpacing.s20),
              AppTextField(label: 'IPK', controller: gpa, errorText: errors['gpa'], keyboardType: const TextInputType.numberWithOptions(decimal: true), monospace: true),
              const SizedBox(height: AppSpacing.s12),
              if (!isEdit)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.s16),
                  child: Text('Password awal = NIM. Mahasiswa wajib menggantinya saat login pertama.', style: AppText.caption),
                ),
              FormErrorText(message: serverError),
              PrimaryButton(label: 'Simpan', loading: saving, onPressed: _save),
            ],
          ),
  );
}
