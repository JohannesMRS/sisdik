import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../core/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/list_group.dart';
import '../../core/widgets/error_state.dart';
import '../../core/widgets/skeleton_box.dart';
import '../../services/admin_service.dart';
import '../../core/widgets/tonal_icon.dart';
import 'admin_widgets.dart';

/// Tab Kelola: menu data akademik beserta jumlahnya. Menu khusus jurusan disembunyikan untuk admin prodi.
class AdminManageScreen extends StatefulWidget {
  final AdminService? service;
  const AdminManageScreen({super.key, this.service});
  @override
  State<AdminManageScreen> createState() => _AdminManageScreenState();
}

class _AdminManageScreenState extends State<AdminManageScreen> {
  late final service = widget.service ?? AdminService();
  bool loading = true;
  String? error;
  Map<String, dynamic> summary = const {};

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    setState(() { loading = true; error = null; });
    try { summary = await service.getSummary(); }
    on DioException catch (e) { error = ApiClient.mapError(e); }
    finally { if (mounted) setState(() => loading = false); }
  }

  Future<void> _open(String location) async {
    await context.push(location);
    if (mounted) await _load();
  }

  Widget _tile(IconData icon, String label, String count, String location, [Tone tone = Tone.primary]) => ListRow(
    leading: Icon(icon),
    leadingTone: tone,
    title: Text(label, style: AppText.bodyMedium),
    // Jumlah (mono) di kanan, lalu chevron.
    trailing: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(count, style: AppText.caption.copyWith(fontFeatures: const [FontFeature.tabularFigures()])),
        const SizedBox(width: AppSpacing.s8),
        const Icon(Icons.chevron_right_rounded, color: AppColors.inkMuted, size: 20),
      ],
    ),
    onTap: () => _open(location),
  );

  @override
  Widget build(BuildContext context) {
    final isDepartment = AdminScopeInfo.of(context).isDepartment;
    return Scaffold(
    appBar: AppBar(title: const Text('Kelola')),
    body: loading
        ? ListView(
            padding: const EdgeInsets.all(AppSpacing.gutter),
            children: const [
              SkeletonCard(),
              SizedBox(height: AppSpacing.s12),
              SkeletonCard(),
            ],
          )
        : error != null
        ? ErrorState(message: error!, onRetry: _load)
        : RefreshIndicator(
            onRefresh: _load,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(AppSpacing.gutter, AppSpacing.s8, AppSpacing.gutter, AppSpacing.s32),
              children: [
                ListGroup(
                  children: [
                    _tile(Icons.school_outlined, 'Mahasiswa', '${summary['students'] ?? 0} aktif', '/admin/students'),
                    _tile(Icons.groups_outlined, 'Rombel', '', '/admin/class-groups'),
                    _tile(Icons.person_outline_rounded, 'Dosen', '${summary['lecturers'] ?? 0} aktif', '/admin/lecturers'),
                    if (isDepartment)
                      _tile(Icons.account_balance_outlined, 'Prodi', '${summary['studyPrograms'] ?? 0} prodi', '/admin/study-programs'),
                    _tile(Icons.menu_book_outlined, 'Mata Kuliah', '${summary['courses'] ?? 0} MK', '/admin/courses'),
                    _tile(Icons.history_edu_outlined, 'Import Nilai Lama', '', '/admin/grade-imports', Tone.success),
                    _tile(Icons.campaign_outlined, 'Pengumuman', '', '/announcements', Tone.success),
                    _tile(Icons.gpp_maybe_outlined, 'Peringatan Keamanan', '', '/admin/security-alerts', Tone.gold),
                  ],
                ),
                if (isDepartment) ...[
                  const SizedBox(height: AppSpacing.s20),
                  ListGroup(
                    children: [
                      _tile(Icons.event_note_outlined, 'Periode Akademik', '', '/admin/periods'),
                      _tile(Icons.admin_panel_settings_outlined, 'Admin Prodi', '', '/admin/admins', Tone.secondary),
                      _tile(Icons.workspace_premium_outlined, 'Jabatan Dosen', '', '/admin/positions', Tone.secondary),
                      _tile(Icons.calendar_month_outlined, 'Kalender Akademik', '', '/admin/calendar'),
                    ],
                  ),
                ],
              ],
            ),
          ),
    );
  }
}
