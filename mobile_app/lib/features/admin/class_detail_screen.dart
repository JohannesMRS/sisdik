import 'dart:async';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import '../../core/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_bottom_sheet.dart';
import '../../core/widgets/confirm_dialog.dart';
import '../../core/widgets/error_state.dart';
import '../../core/widgets/list_group.dart';
import '../../core/widgets/primary_button.dart';
import '../../core/widgets/secondary_button.dart';
import '../../core/widgets/section_header.dart';
import '../../core/widgets/skeleton_box.dart';
import '../../core/widgets/status_text.dart';
import '../../services/admin_service.dart';
import '../../services/schedule_service.dart';
import 'class_schedule_section.dart';

/// Detail kelas: dosen pengampu (koordinator), anggota aktif dan yang dikeluarkan, tambah/keluarkan, hapus kelas.
class ClassDetailScreen extends StatefulWidget {
  final String classId;
  final AdminService? service;
  final ScheduleService? scheduleService;
  const ClassDetailScreen({super.key, required this.classId, this.service, this.scheduleService});
  @override
  State<ClassDetailScreen> createState() => _ClassDetailScreenState();
}

class _ClassDetailScreenState extends State<ClassDetailScreen> {
  late final service = widget.service ?? AdminService();
  bool loading = true;
  String? error;
  Map<String, dynamic>? data;

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    setState(() { loading = true; error = null; });
    try { data = await service.getClass(widget.classId); }
    on DioException catch (e) { error = ApiClient.mapError(e); }
    finally { if (mounted) setState(() => loading = false); }
  }

  void _snack(String message) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  /// Jalankan aksi yang mengembalikan detail kelas terbaru; error server tampil sebagai snackbar.
  Future<void> _run(Future<Map<String, dynamic>> Function() action, String success) async {
    try {
      final updated = await action();
      if (mounted) setState(() => data = updated);
      _snack(success);
    } on DioException catch (e) {
      _snack(ApiClient.mapError(e));
    }
  }

  Future<void> _remove(Map<String, dynamic> member) async {
    final confirmed = await ConfirmDialog.show(
      context,
      title: 'Keluarkan dari kelas',
      content: '${member['name']} tidak lagi melihat tugas kelas ini. Riwayat pengumpulannya tetap tersimpan.',
      actionLabel: 'Keluarkan',
      destructive: true,
    );
    if (!confirmed) return;
    await _run(() => service.removeClassMember(widget.classId, member['id'].toString()), '${member['name']} dikeluarkan.');
  }

  Future<void> _readd(Map<String, dynamic> member) =>
      _run(() => service.addClassMember(widget.classId, member['id'].toString()), '${member['name']} ditambahkan kembali.');

  Future<void> _addMember() async {
    final student = await AppBottomSheet.show<Map<String, dynamic>>(context, title: 'Tambah mahasiswa', child: _StudentPicker(service: service));
    if (student == null) return;
    await _run(() => service.addClassMember(widget.classId, student['id'].toString()), '${student['name']} ditambahkan.');
  }

  Future<void> _editLecturers() async {
    final current = List<dynamic>.from(data!['lecturers'] ?? const []);
    final result = await AppBottomSheet.show<(List<String>, String)>(
      context,
      title: 'Dosen pengampu',
      child: _LecturerPicker(
        service: service,
        initial: {for (final l in current) l['id'].toString()},
        initialCoordinator: current.where((l) => l['isCoordinator'] == true).map((l) => l['id'].toString()).firstOrNull,
      ),
    );
    if (result == null) return;
    await _run(() => service.setClassLecturers(widget.classId, result.$1, result.$2), 'Dosen pengampu diperbarui.');
  }

  Future<void> _delete() async {
    final confirmed = await ConfirmDialog.show(
      context, title: 'Hapus kelas', content: 'Kelas yang sudah punya tugas tidak bisa dihapus.', actionLabel: 'Hapus', destructive: true,
    );
    if (!confirmed) return;
    try {
      await service.deleteClass(widget.classId);
      _snack('Kelas dihapus.');
      if (mounted) Navigator.of(context).maybePop();
    } on DioException catch (e) {
      _snack(ApiClient.mapError(e));
    }
  }

  Widget _body(Map<String, dynamic> info) {
    final members = List<dynamic>.from(info['members'] ?? const []);
    final active = members.where((m) => m['removedAt'] == null).toList();
    final removed = members.where((m) => m['removedAt'] != null).toList();
    return ListView(
      padding: const EdgeInsets.fromLTRB(AppSpacing.gutter, AppSpacing.s8, AppSpacing.gutter, AppSpacing.s32),
      children: [
        Text(
          '${info['classGroup']?['name'] ?? '-'} · ${info['period']?['label'] ?? '-'} · ${info['course']?['credits'] ?? '-'} SKS',
          style: AppText.caption,
        ),
        const SizedBox(height: AppSpacing.section),
        ClassScheduleSection(classId: widget.classId, service: widget.scheduleService),
        const SizedBox(height: AppSpacing.section),
        SectionHeader(title: 'Dosen pengampu', actionLabel: 'Ubah', onAction: _editLecturers),
        ListGroup(
          children: [
            for (final lecturer in info['lecturers'] as List? ?? const [])
              ListRow(
                title: Text(lecturer['name']?.toString() ?? '-'),
                trailing: lecturer['isCoordinator'] == true
                    ? const StatusText(text: 'Koordinator', icon: Icons.star_rounded, color: AppColors.navy)
                    : null,
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.section),
        SectionHeader(title: 'Anggota (${active.length})', actionLabel: 'Tambah', onAction: _addMember),
        if (active.isEmpty)
          Text('Belum ada anggota.', style: AppText.caption)
        else
          ListGroup(
            children: [
              for (final member in active)
                ListRow(
                  title: Text(member['name']?.toString() ?? '-'),
                  subtitle: Text('${member['nim']}${member['source'] == 'manual' ? ' · Ditambahkan manual' : ''}', style: AppText.dataCaption),
                  trailing: IconButton(
                    tooltip: 'Keluarkan ${member['name']}',
                    icon: const Icon(Icons.person_remove_outlined, color: AppColors.danger),
                    onPressed: () => _remove(Map<String, dynamic>.from(member)),
                  ),
                ),
            ],
          ),
        if (removed.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.section),
          SectionHeader(title: 'Dikeluarkan (${removed.length})'),
          ListGroup(
            children: [
              for (final member in removed)
                ListRow(
                  title: Text(member['name']?.toString() ?? '-'),
                  subtitle: Text('${member['nim']}', style: AppText.dataCaption),
                  trailing: IconButton(
                    tooltip: 'Tambahkan kembali ${member['name']}',
                    icon: const Icon(Icons.person_add_alt_outlined),
                    onPressed: () => _readd(Map<String, dynamic>.from(member)),
                  ),
                ),
            ],
          ),
        ],
        const SizedBox(height: AppSpacing.section),
        SecondaryButton(label: 'Hapus kelas', icon: Icons.delete_outline_rounded, destructive: true, onPressed: _delete),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(data == null ? 'Kelas' : '${data!['course']?['code']} · ${data!['course']?['name']}')),
    body: loading && data == null
        ? ListView(padding: const EdgeInsets.all(AppSpacing.gutter), children: const [SkeletonCard()])
        : error != null || data == null
        ? ErrorState(message: error ?? 'Data tidak ditemukan.', onRetry: _load)
        : RefreshIndicator(onRefresh: _load, child: _body(data!)),
  );
}

/// Cari mahasiswa (nama/NIM) lalu pilih satu. Server menolak mahasiswa prodi lain.
class _StudentPicker extends StatefulWidget {
  final AdminService service;
  const _StudentPicker({required this.service});
  @override
  State<_StudentPicker> createState() => _StudentPickerState();
}

class _StudentPickerState extends State<_StudentPicker> {
  List<dynamic> results = [];
  Timer? debounce;

  @override
  void dispose() { debounce?.cancel(); super.dispose(); }

  void _search(String value) {
    debounce?.cancel();
    debounce = Timer(const Duration(milliseconds: 300), () async {
      if (value.trim().length < 2) return setState(() => results = []);
      try {
        final found = await widget.service.getStudents(q: value.trim());
        if (mounted) setState(() => results = found.take(20).toList());
      } on DioException catch (_) {}
    });
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.gutter),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        TextField(
          autofocus: true,
          onChanged: _search,
          style: AppText.body,
          decoration: const InputDecoration(hintText: 'Cari nama atau NIM', prefixIcon: Icon(Icons.search_rounded, size: 20)),
        ),
        const SizedBox(height: AppSpacing.s12),
        ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 320),
          child: ListView(
            shrinkWrap: true,
            children: [
              for (final student in results)
                ListTile(
                  title: Text(student['name']?.toString() ?? '-'),
                  subtitle: Text('${student['nim']} · ${student['classGroup']?['name'] ?? student['studyProgram']?['code'] ?? '-'}'),
                  onTap: () => Navigator.of(context).pop(Map<String, dynamic>.from(student)),
                ),
            ],
          ),
        ),
      ],
    ),
  );
}

/// Pilih dosen pengampu (≥ 1) dan tepat satu koordinator.
class _LecturerPicker extends StatefulWidget {
  final AdminService service;
  final Set<String> initial;
  final String? initialCoordinator;
  const _LecturerPicker({required this.service, required this.initial, this.initialCoordinator});
  @override
  State<_LecturerPicker> createState() => _LecturerPickerState();
}

class _LecturerPickerState extends State<_LecturerPicker> {
  List<dynamic> lecturers = [];
  late final Set<String> chosen = {...widget.initial};
  late String? coordinator = widget.initialCoordinator;

  @override
  void initState() {
    super.initState();
    widget.service.getLecturers().then((value) {
      if (mounted) setState(() => lecturers = value.where((l) => l['isActive'] != false).toList());
    }, onError: (_) {});
  }

  bool get ready => chosen.isNotEmpty && coordinator != null && chosen.contains(coordinator);

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.gutter),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: AppSpacing.s8,
          runSpacing: AppSpacing.s8,
          children: [
            for (final lecturer in lecturers)
              FilterChip(
                label: Text(lecturer['name'].toString()),
                selected: chosen.contains(lecturer['id'].toString()),
                onSelected: (on) => setState(() {
                  final id = lecturer['id'].toString();
                  on ? chosen.add(id) : chosen.remove(id);
                  if (!chosen.contains(coordinator)) coordinator = null;
                }),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.s16),
        Text('Koordinator', style: AppText.caption),
        const SizedBox(height: AppSpacing.s4),
        Wrap(
          spacing: AppSpacing.s8,
          children: [
            for (final lecturer in lecturers.where((l) => chosen.contains(l['id'].toString())))
              ChoiceChip(
                label: Text(lecturer['name'].toString()),
                selected: coordinator == lecturer['id'].toString(),
                onSelected: (_) => setState(() => coordinator = lecturer['id'].toString()),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.s16),
        PrimaryButton(label: 'Simpan', onPressed: ready ? () => Navigator.of(context).pop((chosen.toList(), coordinator!)) : null),
      ],
    ),
  );
}
