import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import '../../core/api_client.dart';
import '../../core/formatters.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/list_group.dart';
import '../../core/widgets/primary_button.dart';
import '../../core/widgets/section_header.dart';
import '../../core/widgets/status_text.dart';
import '../../services/attendance_service.dart';

/// Bagian Presensi di detail kelas mahasiswa: kartu isi kode (bila sesi terbuka), ringkasan, riwayat.
class AttendanceSection extends StatefulWidget {
  final String classId;
  final AttendanceService? service;
  // Membuka kamera mode capture; bisa diganti saat pengujian.
  final Future<FaceCapture?> Function()? captureFace;
  const AttendanceSection({super.key, required this.classId, this.service, this.captureFace});
  @override
  State<AttendanceSection> createState() => _AttendanceSectionState();
}

class _AttendanceSectionState extends State<AttendanceSection> {
  late final service = widget.service ?? AttendanceService();
  final codeController = TextEditingController();
  Map<String, dynamic>? data;
  bool sending = false;
  String? error;

  @override
  void initState() { super.initState(); _load(); }

  @override
  void dispose() { codeController.dispose(); super.dispose(); }

  Future<void> _load() async {
    try {
      final result = await service.getStudentAttendance(widget.classId);
      if (mounted) setState(() => data = result);
    } catch (_) {
      // Gagal memuat presensi tidak menutup detail kelas.
      if (mounted) setState(() => data = null);
    }
  }

  Future<FaceCapture?> _capture() =>
    widget.captureFace?.call() ?? context.push<FaceCapture>('/face?mode=capture');

  Future<void> _submit(Map<String, dynamic> open) async {
    final code = codeController.text;
    FaceCapture? face;
    if (open['requireFace'] == true) {
      face = await _capture();
      if (face == null || !mounted) return;
    }
    setState(() { sending = true; error = null; });
    try {
      await service.checkIn(open['id'].toString(), code, face: face);
      codeController.clear();
      await _load();
    } on DioException catch (e) {
      final body = e.response?.data;
      final message = body is Map && body['error'] is Map ? body['error']['message']?.toString() : null;
      if (mounted) setState(() => error = message ?? ApiClient.mapError(e));
    } finally {
      if (mounted) setState(() => sending = false);
    }
  }

  Widget _openCard(Map<String, dynamic> open) {
    final recorded = open['recorded']?.toString();
    final requireFace = open['requireFace'] == true;
    return AppCard(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text('Presensi pertemuan ${open['meetingNumber']} dibuka', style: AppText.heading),
      const SizedBox(height: AppSpacing.s4),
      Text('Ditutup ${formatDateTime(parseDeadline(open['closesAt']))}${requireFace ? ' · wajib verifikasi wajah' : ''}',
        style: AppText.body.copyWith(color: AppColors.inkMuted)),
      const SizedBox(height: AppSpacing.s12),
      if (recorded != null)
        StatusText(text: 'Anda tercatat ${attendanceStatusLabels[recorded] ?? recorded}', icon: Icons.check_circle_rounded, color: AppColors.success)
      else ...[
        TextField(
          key: const Key('attendanceCodeField'),
          controller: codeController,
          enabled: !sending,
          keyboardType: TextInputType.number,
          maxLength: 6,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          textAlign: TextAlign.center,
          style: AppText.title.copyWith(letterSpacing: 8),
          decoration: InputDecoration(hintText: 'Kode 6 digit', counterText: '', errorText: error),
          onChanged: (_) => setState(() => error = null),
        ),
        const SizedBox(height: AppSpacing.s12),
        ListenableBuilder(
          listenable: codeController,
          builder: (_, _) => PrimaryButton(
            key: const Key('attendanceSubmit'),
            label: requireFace ? 'Lanjut verifikasi wajah' : 'Hadir',
            icon: requireFace ? Icons.face_retouching_natural_rounded : Icons.how_to_reg_rounded,
            loading: sending,
            onPressed: sending || codeController.text.length != 6 ? null : () => _submit(open),
          ),
        ),
      ],
    ]));
  }

  Color _statusColor(String? status) => switch (status) {
    'hadir' => AppColors.success,
    'alpa' => AppColors.danger,
    _ => AppColors.navy,
  };

  @override
  Widget build(BuildContext context) {
    final current = data;
    if (current == null) return const SizedBox.shrink();
    final open = current['openSession'] == null ? null : Map<String, dynamic>.from(current['openSession'] as Map);
    final history = List<dynamic>.from(current['history'] as List? ?? []);
    final summary = Map<String, dynamic>.from(current['summary'] as Map? ?? {});
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const SectionHeader(title: 'Presensi'),
      if (open != null) ...[_openCard(open), const SizedBox(height: AppSpacing.s12)],
      if (history.isEmpty)
        Text('Belum ada riwayat presensi.', style: AppText.body.copyWith(color: AppColors.inkMuted))
      else ...[
        Row(children: [
          Text('${summary['percent'] ?? 0}%', style: AppText.title),
          const SizedBox(width: AppSpacing.s12),
          Expanded(child: Text('Hadir ${summary['hadir']} · Izin ${summary['izin']} · Sakit ${summary['sakit']} · Alpa ${summary['alpa']}',
            style: AppText.body.copyWith(color: AppColors.inkMuted))),
        ]),
        const SizedBox(height: AppSpacing.s8),
        ListGroup(children: [
          for (final item in history.reversed)
            Builder(builder: (_) {
              final row = Map<String, dynamic>.from(item as Map);
              final status = row['status']?.toString();
              return ListRow(
                title: Text('Pertemuan ${row['meetingNumber']}'),
                subtitle: Text(formatDate(parseDeadline(row['openedAt'])), style: AppText.body.copyWith(color: AppColors.inkMuted)),
                trailing: Text(attendanceStatusLabels[status] ?? '-', style: AppText.bodyMedium.copyWith(color: _statusColor(status))),
              );
            }),
        ]),
      ],
    ]);
  }
}
