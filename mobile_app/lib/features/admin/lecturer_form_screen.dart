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

/// Form tambah (tanpa `lecturerId`) atau edit dosen: nama dan NIP; saat edit juga gelar, jenis kelamin, dan kontak.
class LecturerFormScreen extends StatefulWidget {
  final String? lecturerId;
  final AdminService? service;
  const LecturerFormScreen({super.key, this.lecturerId, this.service});
  @override
  State<LecturerFormScreen> createState() => _LecturerFormScreenState();
}

class _LecturerFormScreenState extends State<LecturerFormScreen> {
  late final service = widget.service ?? AdminService();
  bool get isEdit => widget.lecturerId != null;
  final name = TextEditingController();
  final nip = TextEditingController();
  final profile = AdminProfileFields(withTitles: true);
  bool loading = false;
  bool saving = false;
  String? loadError;
  String? serverError;
  Map<String, String?> errors = {};

  @override
  void initState() { super.initState(); if (isEdit) _load(); }

  @override
  void dispose() { name.dispose(); nip.dispose(); profile.dispose(); super.dispose(); }

  Future<void> _load() async {
    setState(() { loading = true; loadError = null; });
    try {
      final lecturer = await service.getLecturer(widget.lecturerId!);
      name.text = lecturer['name']?.toString() ?? '';
      nip.text = lecturer['nip']?.toString() ?? '';
      profile.load(lecturer);
    } on DioException catch (e) {
      loadError = ApiClient.mapError(e);
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> _save() async {
    setState(() {
      serverError = null;
      errors = {'name': validateRequiredText(name.text, 'Nama'), 'nip': validateRequiredText(nip.text, 'NIP')};
    });
    final profileValid = !isEdit || profile.validate();
    if (errors.values.any((value) => value != null) || !profileValid) { setState(() {}); return; }
    final body = {'fullName': name.text.trim(), 'nip': nip.text.trim(), if (isEdit) ...profile.body()};
    setState(() => saving = true);
    try {
      if (isEdit) {
        await service.updateLecturer(widget.lecturerId!, body);
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Data dosen disimpan.')));
        Navigator.of(context).maybePop();
      } else {
        await service.createLecturer(body);
        if (!mounted) return;
        // Matikan indikator simpan sebelum dialog agar tombol tidak terus berputar.
        setState(() => saving = false);
        await showDialog<void>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: const Text('Berhasil'),
            content: const Text('Akun dibuat. Password awal = NIP.'),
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
    appBar: AppBar(title: Text(isEdit ? 'Edit Dosen' : 'Tambah Dosen')),
    body: loading
        ? ListView(padding: const EdgeInsets.all(AppSpacing.gutter), children: const [SkeletonCard()])
        : loadError != null
        ? ErrorState(message: loadError!, onRetry: _load)
        : ListView(
            padding: const EdgeInsets.all(AppSpacing.gutter),
            children: [
              AppTextField(label: 'Nama lengkap', controller: name, errorText: errors['name']),
              const SizedBox(height: AppSpacing.s20),
              AppTextField(label: 'NIP', controller: nip, errorText: errors['nip'], monospace: true),
              if (isEdit) ...[
                const SizedBox(height: AppSpacing.s20),
                AdminProfileFieldsSection(fields: profile, onGenderChanged: (value) => setState(() => profile.gender = value)),
              ],
              const SizedBox(height: AppSpacing.s12),
              if (!isEdit)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.s16),
                  child: Text('Password awal = NIP. Dosen wajib menggantinya saat login pertama.', style: AppText.caption),
                ),
              FormErrorText(message: serverError),
              PrimaryButton(label: 'Simpan', loading: saving, onPressed: _save),
            ],
          ),
  );
}
