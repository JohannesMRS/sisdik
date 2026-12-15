import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import '../../core/api_client.dart';
import '../../core/formatters.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/primary_button.dart';
import '../../services/admin_service.dart';
import '../../services/announcement_service.dart';
import 'announcement_viewer.dart';

enum _ProdiTarget { prodi, angkatan, rombel }

/// Buat/ubah pengumuman. Sasaran mengikuti peran: admin jurusan → seluruh jurusan; admin prodi →
/// prodi/angkatan/rombel; dosen → kelas dari detail kelas (tetap). Saat mengubah, sasaran tidak bisa diganti.
class AnnouncementFormScreen extends StatefulWidget {
  final AnnouncementService? service;
  final AdminService? adminService;
  final AnnouncementViewer? viewer;
  final String? presetClassId;
  final String? presetClassLabel;
  final Map<String, dynamic>? initial;
  const AnnouncementFormScreen({
    super.key, this.service, this.adminService, this.viewer, this.presetClassId, this.presetClassLabel, this.initial,
  });
  @override
  State<AnnouncementFormScreen> createState() => _AnnouncementFormScreenState();
}

class _AnnouncementFormScreenState extends State<AnnouncementFormScreen> {
  final formKey = GlobalKey<FormState>();
  late final service = widget.service ?? AnnouncementService();
  late final adminService = widget.adminService ?? AdminService();
  late final viewer = widget.viewer ?? AnnouncementViewer.of(context);
  late final title = TextEditingController(text: widget.initial?['title']?.toString() ?? '');
  late final body = TextEditingController(text: widget.initial?['body']?.toString() ?? '');
  final cohort = TextEditingController();
  late bool pinned = widget.initial?['pinned'] == true;
  late String audience = widget.initial?['audience']?.toString() ?? 'all';
  late DateTime? expiresOn = DateTime.tryParse(widget.initial?['expiresAt']?.toString() ?? '')?.toLocal();
  _ProdiTarget target = _ProdiTarget.prodi;
  String? groupId;
  List<dynamic> groups = [];
  String? serverError;
  bool saving = false;

  bool get editing => widget.initial != null;
  bool get isClass => widget.presetClassId != null || viewer.role == 'lecturer';
  bool get isProdiAdmin => viewer.role == 'admin' && !viewer.isDepartmentAdmin;

  @override
  void initState() {
    super.initState();
    if (!editing && widget.presetClassId == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (isProdiAdmin) _loadGroups();
      });
    }
  }

  Future<void> _loadGroups() async {
    try {
      final loaded = await adminService.getClassGroups();
      if (mounted) setState(() => groups = loaded);
    } on DioException catch (_) {}
  }

  @override
  void dispose() { title.dispose(); body.dispose(); cohort.dispose(); super.dispose(); }

  Map<String, dynamic> _payload() {
    final common = {
      'title': title.text.trim(),
      'body': body.text.trim(),
      'pinned': pinned,
      // Berlaku sampai akhir hari yang dipilih (waktu perangkat).
      'expiresAt': expiresOn == null
          ? null
          : DateTime(expiresOn!.year, expiresOn!.month, expiresOn!.day, 23, 59, 59).toUtc().toIso8601String(),
    };
    if (editing) return {if (!isClass) 'audience': audience, ...common};
    if (isClass) return {'scope': 'class', 'classId': widget.presetClassId, ...common};
    if (!isProdiAdmin) return {'scope': 'department', 'audience': audience, ...common};
    return {
      'scope': 'study_program',
      'audience': audience,
      if (target == _ProdiTarget.angkatan) 'cohortYear': int.parse(cohort.text.trim()),
      if (target == _ProdiTarget.rombel) 'classGroupId': groupId,
      ...common,
    };
  }

  Future<void> _save() async {
    if (!formKey.currentState!.validate()) return;
    setState(() { saving = true; serverError = null; });
    try {
      final saved = editing
          ? await service.update(widget.initial!['id'].toString(), _payload())
          : await service.create(_payload());
      if (mounted) Navigator.of(context).maybePop(saved);
    } on DioException catch (e) {
      if (mounted) setState(() { serverError = ApiClient.mapError(e); saving = false; });
    }
  }

  Future<void> _pickExpiry() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context, firstDate: now, lastDate: DateTime(now.year + 1, 12, 31), initialDate: expiresOn ?? now,
    );
    if (picked != null) setState(() => expiresOn = picked);
  }

  List<Widget> _targetFields() {
    if (editing) {
      return [Text('Untuk ${widget.initial?['targetLabel'] ?? '-'}', style: AppText.caption)];
    }
    if (isClass) {
      return [Text('Untuk kelas ${widget.presetClassLabel ?? ''}', style: AppText.bodyMedium)];
    }
    if (!isProdiAdmin) return [Text('Untuk seluruh jurusan', style: AppText.bodyMedium)];
    return [
      Wrap(spacing: AppSpacing.s8, children: [
        for (final (value, label) in [(_ProdiTarget.prodi, 'Prodi'), (_ProdiTarget.angkatan, 'Angkatan'), (_ProdiTarget.rombel, 'Rombel')])
          ChoiceChip(label: Text(label), selected: target == value, onSelected: (_) => setState(() => target = value)),
      ]),
      if (target == _ProdiTarget.angkatan) ...[
        const SizedBox(height: AppSpacing.s12),
        TextFormField(
          key: const Key('announcementCohort'),
          controller: cohort,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: 'Angkatan', hintText: 'mis. 2025'),
          validator: (value) => RegExp(r'^\d{4}$').hasMatch(value?.trim() ?? '') ? null : 'Angkatan ditulis 4 angka.',
        ),
      ],
      if (target == _ProdiTarget.rombel) ...[
        const SizedBox(height: AppSpacing.s12),
        DropdownButtonFormField<String>(
          key: const Key('announcementGroup'),
          initialValue: groupId,
          decoration: const InputDecoration(labelText: 'Rombel'),
          items: [for (final g in groups) DropdownMenuItem(value: g['id'].toString(), child: Text(g['name']?.toString() ?? '-'))],
          onChanged: (value) => setState(() => groupId = value),
          validator: (value) => value == null ? 'Rombel wajib dipilih.' : null,
        ),
      ],
    ];
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(editing ? 'Ubah pengumuman' : 'Buat pengumuman')),
    body: Form(
      key: formKey,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(AppSpacing.gutter, AppSpacing.s8, AppSpacing.gutter, AppSpacing.s32),
        children: [
          ..._targetFields(),
          if (!isClass) ...[
            const SizedBox(height: AppSpacing.s12),
            DropdownButtonFormField<String>(
              initialValue: audience,
              decoration: const InputDecoration(labelText: 'Penerima'),
              items: const [
                DropdownMenuItem(value: 'all', child: Text('Mahasiswa dan dosen')),
                DropdownMenuItem(value: 'students', child: Text('Mahasiswa saja')),
                DropdownMenuItem(value: 'lecturers', child: Text('Dosen saja')),
              ],
              onChanged: (value) => setState(() => audience = value ?? audience),
            ),
          ],
          const SizedBox(height: AppSpacing.s12),
          TextFormField(
            key: const Key('announcementTitle'),
            controller: title,
            maxLength: 150,
            decoration: const InputDecoration(labelText: 'Judul'),
            validator: (value) => value == null || value.trim().isEmpty ? 'Judul wajib diisi.' : null,
          ),
          TextFormField(
            key: const Key('announcementBody'),
            controller: body,
            maxLength: 5000,
            minLines: 4,
            maxLines: 12,
            decoration: const InputDecoration(labelText: 'Isi', alignLabelWithHint: true),
            validator: (value) => value == null || value.trim().isEmpty ? 'Isi wajib diisi.' : null,
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Sematkan di atas'),
            value: pinned,
            onChanged: (value) => setState(() => pinned = value),
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Berlaku sampai'),
            subtitle: Text(expiresOn == null ? 'Tanpa batas' : formatDate(expiresOn)),
            trailing: expiresOn == null
                ? const Icon(Icons.event_outlined)
                : IconButton(tooltip: 'Hapus batas', icon: const Icon(Icons.close_rounded), onPressed: () => setState(() => expiresOn = null)),
            onTap: _pickExpiry,
          ),
          if (serverError != null) ...[
            Text(serverError!, style: AppText.body.copyWith(color: AppColors.danger)),
            const SizedBox(height: AppSpacing.s12),
          ],
          PrimaryButton(key: const Key('announcementSave'), label: editing ? 'Simpan' : 'Kirim', onPressed: saving ? null : _save),
        ],
      ),
    ),
  );
}
