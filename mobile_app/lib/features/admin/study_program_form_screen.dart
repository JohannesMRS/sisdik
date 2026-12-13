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
import 'admin_widgets.dart';

/// Form tambah (tanpa `programId`) atau edit program studi: kode dan nama.
class StudyProgramFormScreen extends StatefulWidget {
  final String? programId;
  final AdminService? service;
  const StudyProgramFormScreen({super.key, this.programId, this.service});
  @override
  State<StudyProgramFormScreen> createState() => _StudyProgramFormScreenState();
}

class _StudyProgramFormScreenState extends State<StudyProgramFormScreen> {
  late final service = widget.service ?? AdminService();
  bool get isEdit => widget.programId != null;
  final code = TextEditingController();
  final name = TextEditingController();
  String degreeLevel = 'D4';
  bool loading = false;
  bool saving = false;
  String? loadError;
  String? serverError;
  Map<String, String?> errors = {};

  @override
  void initState() { super.initState(); if (isEdit) _load(); }

  @override
  void dispose() { code.dispose(); name.dispose(); super.dispose(); }

  Future<void> _load() async {
    setState(() { loading = true; loadError = null; });
    try {
      // Tidak ada endpoint detail prodi; cari di daftar.
      final programs = await service.getStudyPrograms();
      final program = programs.cast<Map>().firstWhere((item) => item['id'] == widget.programId, orElse: () => const {});
      if (program.isEmpty) {
        loadError = 'Data tidak ditemukan.';
      } else {
        code.text = program['code']?.toString() ?? '';
        name.text = program['name']?.toString() ?? '';
        degreeLevel = program['degreeLevel']?.toString() ?? 'D4';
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
      errors = {'code': validateRequiredText(code.text, 'Kode prodi'), 'name': validateRequiredText(name.text, 'Nama prodi')};
    });
    if (errors.values.any((value) => value != null)) return;
    setState(() => saving = true);
    try {
      if (isEdit) {
        await service.updateStudyProgram(widget.programId!, code.text.trim(), name.text.trim(), degreeLevel: degreeLevel);
      } else {
        await service.createStudyProgram(code.text.trim(), name.text.trim(), degreeLevel: degreeLevel);
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Program studi disimpan.')));
      Navigator.of(context).maybePop();
    } on DioException catch (e) {
      serverError = ApiClient.mapError(e);
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(isEdit ? 'Edit Prodi' : 'Tambah Prodi')),
    body: loading
        ? ListView(padding: const EdgeInsets.all(AppSpacing.gutter), children: const [SkeletonCard()])
        : loadError != null
        ? ErrorState(message: loadError!, onRetry: _load)
        : ListView(
            padding: const EdgeInsets.all(AppSpacing.gutter),
            children: [
              AppTextField(label: 'Kode', controller: code, errorText: errors['code'], hintText: 'mis. TRPL', monospace: true),
              const SizedBox(height: AppSpacing.s20),
              AppTextField(label: 'Nama program studi', controller: name, errorText: errors['name']),
              const SizedBox(height: AppSpacing.s20),
              Text('Jenjang', style: AppText.label),
              const SizedBox(height: AppSpacing.s8),
              DropdownButtonFormField<String>(
                key: const Key('degreeLevelField'),
                style: AppText.body,
                initialValue: degreeLevel,
                items: const [
                  DropdownMenuItem(value: 'D3', child: Text('D3 · 6 semester')),
                  DropdownMenuItem(value: 'D4', child: Text('D4 · 8 semester')),
                ],
                onChanged: (value) => setState(() => degreeLevel = value ?? degreeLevel),
              ),
              const SizedBox(height: AppSpacing.s20),
              FormErrorText(message: serverError),
              PrimaryButton(label: 'Simpan', loading: saving, onPressed: _save),
            ],
          ),
  );
}
