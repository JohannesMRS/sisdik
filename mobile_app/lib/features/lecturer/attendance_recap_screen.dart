import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import '../../core/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/error_state.dart';
import '../../core/widgets/list_group.dart';
import '../../core/widgets/skeleton_box.dart';
import '../../services/attendance_service.dart';

/// Rekap kehadiran per mahasiswa dari sesi yang sudah ditutup.
class AttendanceRecapScreen extends StatefulWidget {
  final String classId;
  final AttendanceService? service;
  const AttendanceRecapScreen({super.key, required this.classId, this.service});
  @override
  State<AttendanceRecapScreen> createState() => _AttendanceRecapScreenState();
}

class _AttendanceRecapScreenState extends State<AttendanceRecapScreen> {
  late final service = widget.service ?? AttendanceService();
  bool loading = true;
  String? error;
  Map<String, dynamic>? recap;

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    setState(() { loading = true; error = null; });
    try { recap = await service.getRecap(widget.classId); }
    on DioException catch (e) { error = ApiClient.mapError(e); }
    finally { if (mounted) setState(() => loading = false); }
  }

  Color _percentColor(num percent) => percent >= 75 ? AppColors.success : percent >= 50 ? AppColors.amber : AppColors.danger;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Rekap Presensi')),
    body: loading
      ? const Padding(padding: EdgeInsets.all(AppSpacing.gutter), child: SkeletonCard())
      : error != null
        ? ErrorState(message: error!, onRetry: _load)
        : _body(),
  );

  Widget _body() {
    final sessions = List<dynamic>.from(recap?['sessions'] as List? ?? []);
    final students = List<dynamic>.from(recap?['students'] as List? ?? []);
    if (sessions.isEmpty) {
      return const EmptyState(title: 'Belum ada presensi.', description: 'Rekap muncul setelah sesi presensi ditutup.');
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(padding: const EdgeInsets.fromLTRB(AppSpacing.gutter, AppSpacing.s8, AppSpacing.gutter, AppSpacing.s32), children: [
        Text('${sessions.length} pertemuan', style: AppText.body.copyWith(color: AppColors.inkMuted)),
        const SizedBox(height: AppSpacing.s12),
        ListGroup(children: [
          for (final item in students)
            Builder(builder: (_) {
              final s = Map<String, dynamic>.from(item as Map);
              final percent = (s['percent'] as num?) ?? 0;
              return ListRow(
                title: Text(s['name']?.toString() ?? ''),
                subtitle: Text('H ${s['hadir']} · I ${s['izin']} · S ${s['sakit']} · A ${s['alpa']}',
                  style: AppText.data.copyWith(color: AppColors.inkMuted)),
                trailing: Text('$percent%', style: AppText.bodyMedium.copyWith(color: _percentColor(percent))),
              );
            }),
        ]),
      ]),
    );
  }
}
