import 'dart:async';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import '../../core/api_client.dart';
import '../../core/formatters.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_bottom_sheet.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/error_state.dart';
import '../../core/widgets/list_group.dart';
import '../../core/widgets/section_header.dart';
import '../../core/widgets/secondary_button.dart';
import '../../core/widgets/skeleton_box.dart';
import '../../services/attendance_service.dart';

/// Satu sesi presensi: kode besar untuk ditampilkan di kelas, daftar mahasiswa, ubah status manual.
class AttendanceSessionScreen extends StatefulWidget {
  final String sessionId;
  final AttendanceService? service;
  const AttendanceSessionScreen({super.key, required this.sessionId, this.service});
  @override
  State<AttendanceSessionScreen> createState() => _AttendanceSessionScreenState();
}

class _AttendanceSessionScreenState extends State<AttendanceSessionScreen> {
  late final service = widget.service ?? AttendanceService();
  bool loading = true;
  String? error;
  Map<String, dynamic>? session;
  Timer? _refresh;

  @override
  void initState() {
    super.initState();
    _load();
    // Selama sesi terbuka, daftar hadir diperbarui berkala.
    _refresh = Timer.periodic(const Duration(seconds: 10), (_) {
      if (session?['isOpen'] == true) _load(silent: true);
    });
  }

  @override
  void dispose() { _refresh?.cancel(); super.dispose(); }

  Future<void> _load({bool silent = false}) async {
    if (!silent) setState(() { loading = true; error = null; });
    try {
      final data = await service.getSession(widget.sessionId);
      if (mounted) setState(() => session = data);
    } on DioException catch (e) {
      if (!silent && mounted) setState(() => error = ApiClient.mapError(e));
    } finally {
      if (!silent && mounted) setState(() => loading = false);
    }
  }

  void _snack(String message) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));

  Future<void> _changeStatus(Map<String, dynamic> student) async {
    final chosen = await AppBottomSheet.show<String>(context, title: student['name']?.toString() ?? '',
      child: Column(children: [
        for (final entry in attendanceStatusLabels.entries)
          ListTile(
            title: Text(entry.value),
            trailing: student['status'] == entry.key ? const Icon(Icons.check_rounded, color: AppColors.navy) : null,
            onTap: () => Navigator.of(context).pop(entry.key),
          ),
      ]));
    if (chosen == null || chosen == student['status'] || !mounted) return;
    try {
      await service.setStatus(widget.sessionId, student['studentId'].toString(), chosen);
      await _load(silent: true);
    } on DioException catch (e) {
      if (mounted) _snack(ApiClient.mapError(e));
    }
  }

  Future<void> _close() async {
    final ok = await showDialog<bool>(context: context, builder: (context) => AlertDialog(
      title: const Text('Tutup presensi?'),
      content: const Text('Mahasiswa yang belum mengisi akan tercatat Alpa.'),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Batal')),
        TextButton(onPressed: () => Navigator.of(context).pop(true), child: const Text('Tutup')),
      ],
    ));
    if (ok != true) return;
    try {
      await service.closeSession(widget.sessionId);
      await _load(silent: true);
    } on DioException catch (e) {
      if (mounted) _snack(ApiClient.mapError(e));
    }
  }

  Color _statusColor(String? status) => switch (status) {
    'hadir' => AppColors.success,
    'alpa' => AppColors.danger,
    'izin' || 'sakit' => AppColors.navy,
    _ => AppColors.inkMuted,
  };

  @override
  Widget build(BuildContext context) {
    final data = session;
    return Scaffold(
      appBar: AppBar(title: Text(data == null ? 'Presensi' : 'Presensi · Pertemuan ${data['meetingNumber']}')),
      body: loading
        ? const Padding(padding: EdgeInsets.all(AppSpacing.gutter), child: SkeletonCard())
        : error != null
          ? ErrorState(message: error!, onRetry: _load)
          : RefreshIndicator(onRefresh: _load, child: _body(data!)),
    );
  }

  Widget _body(Map<String, dynamic> data) {
    final students = List<Map<String, dynamic>>.from((data['students'] as List? ?? []).map((e) => Map<String, dynamic>.from(e as Map)));
    final hadir = students.where((s) => s['status'] == 'hadir').length;
    final isOpen = data['isOpen'] == true;
    final code = data['code']?.toString();
    return ListView(padding: const EdgeInsets.fromLTRB(AppSpacing.gutter, AppSpacing.s8, AppSpacing.gutter, AppSpacing.s32), children: [
      AppCard(child: Column(children: [
        if (isOpen && code != null) ...[
          Text('Kode presensi', style: AppText.body.copyWith(color: AppColors.inkMuted)),
          const SizedBox(height: AppSpacing.s8),
          Text(formatAttendanceCode(code), style: AppText.title.copyWith(fontSize: 44, letterSpacing: 4, fontFeatures: const [FontFeature.tabularFigures()])),
          const SizedBox(height: AppSpacing.s8),
          Text('Ditutup ${formatDateTime(parseDeadline(data['closesAt']))}${data['requireFace'] == true ? ' · wajib wajah' : ''}',
            style: AppText.body.copyWith(color: AppColors.inkMuted)),
        ] else
          Text('Sesi ditutup', style: AppText.heading.copyWith(color: AppColors.inkMuted)),
        const SizedBox(height: AppSpacing.s12),
        Text('$hadir/${students.length} hadir', style: AppText.bodyMedium),
      ])),
      const SizedBox(height: AppSpacing.section),
      const SectionHeader(title: 'Mahasiswa'),
      ListGroup(children: [
        for (final student in students)
          ListRow(
            onTap: () => _changeStatus(student),
            title: Text(student['name']?.toString() ?? ''),
            subtitle: Text(student['nim']?.toString() ?? '', style: AppText.data.copyWith(color: AppColors.inkMuted)),
            trailing: Text(
              attendanceStatusLabels[student['status']] ?? 'Belum',
              style: AppText.bodyMedium.copyWith(color: _statusColor(student['status']?.toString())),
            ),
          ),
      ]),
      if (isOpen) ...[
        const SizedBox(height: AppSpacing.s24),
        SecondaryButton(label: 'Tutup sekarang', icon: Icons.lock_outline_rounded, onPressed: _close),
      ],
    ]);
  }
}
