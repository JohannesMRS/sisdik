import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import '../../core/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_bottom_sheet.dart';
import '../../core/widgets/app_text_field.dart';
import '../../core/widgets/confirm_dialog.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/error_state.dart';
import '../../core/widgets/list_group.dart';
import '../../core/widgets/primary_button.dart';
import '../../core/widgets/skeleton_box.dart';
import '../../core/widgets/status_text.dart';
import '../../core/validators.dart';
import '../../services/admin_service.dart';
import 'admin_widgets.dart';

/// Akun admin prodi (khusus admin jurusan): tambah, nonaktif/aktif, reset password.
class AdminAccountListScreen extends StatefulWidget {
  final AdminService? service;
  const AdminAccountListScreen({super.key, this.service});
  @override
  State<AdminAccountListScreen> createState() => _AdminAccountListScreenState();
}

class _AdminAccountListScreenState extends State<AdminAccountListScreen> {
  late final service = widget.service ?? AdminService();
  bool loading = true;
  String? error;
  List<dynamic> admins = [];

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    setState(() { loading = true; error = null; });
    try { admins = await service.getAdmins(); }
    on DioException catch (e) { error = ApiClient.mapError(e); }
    finally { if (mounted) setState(() => loading = false); }
  }

  Future<void> _action(Map<String, dynamic> admin, String action) async {
    final active = admin['isActive'] != false;
    final (title, content, label) = switch (action) {
      'reset' => ('Reset password', 'Password ${admin['name']} kembali ke ID akunnya dan wajib diganti.', 'Reset'),
      _ => active
          ? ('Nonaktifkan akun', '${admin['name']} tidak bisa login dan semua sesinya dicabut.', 'Nonaktifkan')
          : ('Aktifkan akun', '${admin['name']} bisa login kembali.', 'Aktifkan'),
    };
    final confirmed = await ConfirmDialog.show(context, title: title, content: content, actionLabel: label, destructive: action != 'reset' && active);
    if (!confirmed) return;
    try {
      if (action == 'reset') {
        await service.resetAdminPassword(admin['id'].toString());
      } else {
        await service.setAdminActive(admin['id'].toString(), !active);
      }
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$title berhasil.')));
      await _load();
    } on DioException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(ApiClient.mapError(e))));
    }
  }

  Future<void> _create() async {
    final saved = await AppBottomSheet.show<bool>(context, title: 'Tambah admin prodi', child: _AdminForm(service: service));
    if (saved == true) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final programAdmins = admins.where((item) => item['scope'] == 'study_program').toList();
    return Scaffold(
      appBar: AppBar(title: const Text('Admin Prodi')),
      floatingActionButton: FloatingActionButton.extended(onPressed: _create, icon: const Icon(Icons.add_rounded), label: const Text('Tambah')),
      body: loading
          ? ListView(padding: const EdgeInsets.all(AppSpacing.gutter), children: const [SkeletonCard()])
          : error != null
          ? ErrorState(message: error!, onRetry: _load)
          : programAdmins.isEmpty
          ? const EmptyState(icon: Icons.admin_panel_settings_rounded, title: 'Belum ada admin prodi.', description: 'Tambah satu admin untuk setiap prodi.')
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(AppSpacing.gutter, AppSpacing.s8, AppSpacing.gutter, 96),
                children: [
                  ListGroup(
                    children: [
                      for (final item in programAdmins)
                        Builder(builder: (_) {
                          final admin = Map<String, dynamic>.from(item);
                          return ListRow(
                            title: Text(admin['name']?.toString() ?? '-'),
                            subtitle: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('${admin['identifier']} · ${admin['studyProgram']?['code'] ?? '-'}', style: AppText.dataCaption),
                                if (admin['isActive'] == false) const StatusText(text: 'Nonaktif', icon: Icons.block_rounded, color: AppColors.danger),
                              ],
                            ),
                            trailing: PopupMenuButton<String>(
                              tooltip: 'Aksi akun',
                              onSelected: (value) => _action(admin, value),
                              itemBuilder: (_) => [
                                PopupMenuItem(value: 'active', child: Text(admin['isActive'] == false ? 'Aktifkan' : 'Nonaktifkan')),
                                const PopupMenuItem(value: 'reset', child: Text('Reset password')),
                              ],
                            ),
                          );
                        }),
                    ],
                  ),
                ],
              ),
            ),
    );
  }
}

class _AdminForm extends StatefulWidget {
  final AdminService service;
  const _AdminForm({required this.service});
  @override
  State<_AdminForm> createState() => _AdminFormState();
}

class _AdminFormState extends State<_AdminForm> {
  final identifier = TextEditingController();
  final name = TextEditingController();
  String? programId;
  List<dynamic> programs = [];
  bool saving = false;
  String? serverError;
  Map<String, String?> errors = {};

  @override
  void initState() {
    super.initState();
    widget.service.getStudyPrograms().then((value) { if (mounted) setState(() => programs = value); }).catchError((_) {});
  }

  @override
  void dispose() { identifier.dispose(); name.dispose(); super.dispose(); }

  Future<void> _save() async {
    setState(() {
      serverError = null;
      errors = {
        'identifier': validateRequiredText(identifier.text, 'ID akun'),
        'name': validateRequiredText(name.text, 'Nama'),
        'program': programId == null ? 'Program studi wajib dipilih.' : null,
      };
    });
    if (errors.values.any((value) => value != null)) return;
    setState(() => saving = true);
    try {
      await widget.service.createAdmin({'identifier': identifier.text.trim(), 'fullName': name.text.trim(), 'studyProgramId': programId});
      if (mounted) Navigator.of(context).pop(true);
    } on DioException catch (e) {
      serverError = ApiClient.mapError(e);
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.gutter),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppTextField(label: 'ID akun (NIP/kode)', controller: identifier, errorText: errors['identifier'], monospace: true),
        const SizedBox(height: AppSpacing.s12),
        AppTextField(label: 'Nama lengkap', controller: name, errorText: errors['name']),
        const SizedBox(height: AppSpacing.s12),
        DropdownButtonFormField<String>(
          style: AppText.body,
          initialValue: programId,
          isExpanded: true,
          decoration: InputDecoration(errorText: errors['program'], hintText: 'Pilih program studi'),
          items: [for (final program in programs) DropdownMenuItem(value: program['id'].toString(), child: Text(program['name'].toString()))],
          onChanged: (value) => setState(() => programId = value),
        ),
        const SizedBox(height: AppSpacing.s8),
        Text('Password awal = ID akun, wajib diganti saat login pertama.', style: AppText.caption),
        const SizedBox(height: AppSpacing.s16),
        FormErrorText(message: serverError),
        PrimaryButton(label: 'Simpan', loading: saving, onPressed: _save),
      ],
    ),
  );
}
