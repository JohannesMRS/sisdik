import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import '../../core/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/validators.dart';
import '../../core/widgets/app_text_field.dart';
import '../../core/widgets/error_state.dart';
import '../../core/widgets/primary_button.dart';
import '../../core/widgets/skeleton_box.dart';
import '../../services/admin_service.dart';
import 'admin_profile_fields.dart';
import 'admin_widgets.dart';

const studentStatusLabels = {'aktif': 'Aktif', 'cuti': 'Cuti', 'lulus': 'Lulus', 'keluar': 'Keluar'};

/// Form tambah (tanpa `studentId`) atau edit mahasiswa: nama, NIM, prodi, angkatan, rombel
/// (+ status dan penyesuaian semester saat edit). IPK tidak diisi admin: berasal dari nilai dosen.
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
  final cohort = TextEditingController();
  final adjustment = TextEditingController(text: '0');
  final profile = AdminProfileFields();
  String? programId;
  String? classGroupId;
  String status = 'aktif';
  List<dynamic> programs = [];
  List<dynamic> classGroups = [];
  bool isDepartment = true;
  bool loading = true;
  bool saving = false;
  String? loadError;
  String? serverError;
  Map<String, String?> errors = {};

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (loading && programs.isEmpty && loadError == null) {
      final scope = AdminScopeInfo.of(context);
      isDepartment = scope.isDepartment;
      programId = scope.studyProgram?['id']?.toString();
      _load();
    }
  }

  @override
  void dispose() { name.dispose(); nim.dispose(); cohort.dispose(); adjustment.dispose(); profile.dispose(); super.dispose(); }

  int? get cohortYear => int.tryParse(cohort.text.trim());

  Future<void> _load() async {
    setState(() { loading = true; loadError = null; });
    try {
      if (isDepartment) programs = await service.getStudyPrograms();
      if (isEdit) {
        final student = await service.getStudent(widget.studentId!);
        name.text = student['name']?.toString() ?? '';
        nim.text = student['nim']?.toString() ?? '';
        cohort.text = student['cohortYear']?.toString() ?? '';
        adjustment.text = (student['semesterAdjustment'] ?? 0).toString();
        status = student['status']?.toString() ?? 'aktif';
        programId = student['studyProgram'] is Map ? student['studyProgram']['id']?.toString() : programId;
        classGroupId = student['classGroup'] is Map ? student['classGroup']['id']?.toString() : null;
        profile.load(student);
      }
      await _loadClassGroups();
    } on DioException catch (e) {
      loadError = ApiClient.mapError(e);
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  /// Rombel pilihan mengikuti prodi dan angkatan yang sedang diisi.
  Future<void> _loadClassGroups() async {
    if (programId == null || cohortYear == null) {
      classGroups = [];
    } else {
      classGroups = await service.getClassGroups(studyProgramId: programId, cohortYear: cohortYear);
    }
    if (!classGroups.any((group) => group['id'].toString() == classGroupId)) classGroupId = null;
  }

  Future<void> _refreshGroups() async {
    try { await _loadClassGroups(); } on DioException catch (_) { classGroups = []; }
    if (mounted) setState(() {});
  }

  Future<void> _save() async {
    final year = cohortYear;
    final adjust = int.tryParse(adjustment.text.trim());
    setState(() {
      serverError = null;
      errors = {
        'name': validateRequiredText(name.text, 'Nama'),
        'nim': validateRequiredText(nim.text, 'NIM'),
        'program': isDepartment && programId == null ? 'Program studi wajib dipilih.' : null,
        'cohort': year == null || year < 2000 || year > 2100 ? 'Angkatan harus tahun, mis. 2025.' : null,
        'adjustment': isEdit && (adjust == null || adjust < -8 || adjust > 8) ? 'Isi angka −8 sampai 8.' : null,
      };
    });
    final profileValid = !isEdit || profile.validate();
    if (errors.values.any((value) => value != null) || !profileValid) { setState(() {}); return; }
    final body = <String, dynamic>{
      'fullName': name.text.trim(),
      'nim': nim.text.trim(),
      'cohortYear': year,
      if (isDepartment) 'studyProgramId': programId,
      if (classGroupId != null) 'classGroupId': classGroupId,
      if (isEdit && classGroupId == null) 'classGroupId': null,
      if (isEdit) 'status': status,
      if (isEdit) 'semesterAdjustment': adjust,
      if (isEdit) ...profile.body(),
    };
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

  Widget _label(String text) => Padding(
    padding: const EdgeInsets.only(bottom: AppSpacing.s8),
    child: Text(text, style: AppText.label),
  );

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
              if (isDepartment) ...[
                _label('Program studi'),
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
                  onChanged: (value) { programId = value; _refreshGroups(); },
                ),
                const SizedBox(height: AppSpacing.s20),
              ],
              AppTextField(
                label: 'Angkatan',
                controller: cohort,
                errorText: errors['cohort'],
                hintText: 'mis. 2025',
                keyboardType: TextInputType.number,
                monospace: true,
                onChanged: (_) => _refreshGroups(),
              ),
              const SizedBox(height: AppSpacing.s20),
              _label('Rombel'),
              DropdownButtonFormField<String>(
                key: ValueKey('classGroupField-${classGroups.length}-$classGroupId'),
                style: AppText.body,
                initialValue: classGroupId,
                isExpanded: true,
                decoration: InputDecoration(
                  hintText: classGroups.isEmpty ? 'Belum ada rombel untuk angkatan ini' : 'Pilih rombel (opsional)',
                ),
                items: [
                  for (final group in classGroups)
                    DropdownMenuItem(value: group['id'].toString(), child: Text(group['name'].toString())),
                ],
                onChanged: (value) => setState(() => classGroupId = value),
              ),
              if (isEdit) ...[
                const SizedBox(height: AppSpacing.s20),
                _label('Status'),
                DropdownButtonFormField<String>(
                  style: AppText.body,
                  initialValue: status,
                  items: [
                    for (final entry in studentStatusLabels.entries) DropdownMenuItem(value: entry.key, child: Text(entry.value)),
                  ],
                  onChanged: (value) => setState(() => status = value ?? status),
                ),
                const SizedBox(height: AppSpacing.s20),
                AppTextField(
                  label: 'Penyesuaian semester',
                  controller: adjustment,
                  errorText: errors['adjustment'],
                  keyboardType: const TextInputType.numberWithOptions(signed: true),
                  monospace: true,
                ),
                const SizedBox(height: AppSpacing.s4),
                Text('Kurangi 1 untuk setiap semester cuti.', style: AppText.caption),
                const SizedBox(height: AppSpacing.s20),
                AdminProfileFieldsSection(fields: profile, onGenderChanged: (value) => setState(() => profile.gender = value)),
              ],
              const SizedBox(height: AppSpacing.s12),
              if (!isEdit)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.s16),
                  child: Text('Password awal = NIM. Mahasiswa wajib menggantinya saat login pertama. IPK terisi otomatis dari nilai dosen.', style: AppText.caption),
                ),
              FormErrorText(message: serverError),
              PrimaryButton(label: 'Simpan', loading: saving, onPressed: _save),
            ],
          ),
  );
}
