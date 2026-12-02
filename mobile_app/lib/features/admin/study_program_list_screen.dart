import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../core/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/confirm_dialog.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/error_state.dart';
import '../../core/widgets/skeleton_box.dart';
import '../../services/admin_service.dart';

/// Daftar program studi: kode, nama, jumlah mahasiswa & MK; ketuk untuk edit, ikon hapus.
class StudyProgramListScreen extends StatefulWidget {
  final AdminService? service;
  const StudyProgramListScreen({super.key, this.service});
  @override
  State<StudyProgramListScreen> createState() => _StudyProgramListScreenState();
}

class _StudyProgramListScreenState extends State<StudyProgramListScreen> {
  late final service = widget.service ?? AdminService();
  bool loading = true;
  String? error;
  List<dynamic> programs = [];

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    setState(() { loading = true; error = null; });
    try { programs = await service.getStudyPrograms(); }
    on DioException catch (e) { error = ApiClient.mapError(e); }
    finally { if (mounted) setState(() => loading = false); }
  }

  Future<void> _open(String location) async {
    await context.push(location);
    if (mounted) await _load();
  }

  Future<void> _delete(Map<String, dynamic> program) async {
    final confirmed = await ConfirmDialog.show(
      context,
      title: 'Hapus prodi',
      content: 'Hapus ${program['name']}? Prodi yang masih dipakai mahasiswa atau mata kuliah tidak bisa dihapus.',
      actionLabel: 'Hapus',
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    try {
      await service.deleteStudyProgram(program['id'].toString());
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Program studi dihapus.')));
      await _load();
    } on DioException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(ApiClient.mapError(e))));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Program Studi')),
    floatingActionButton: FloatingActionButton.extended(
      onPressed: () => _open('/admin/study-programs/new'),
      icon: const Icon(Icons.add_rounded),
      label: const Text('Tambah'),
    ),
    body: loading
        ? ListView(padding: const EdgeInsets.all(AppSpacing.lg), children: const [SkeletonCard(), SizedBox(height: AppSpacing.md), SkeletonCard()])
        : error != null
            ? ErrorState(message: error!, onRetry: _load)
            : programs.isEmpty
                ? const EmptyState(icon: Icons.account_balance_rounded, title: 'Belum ada program studi.', description: 'Tekan Tambah untuk membuat prodi.')
                : RefreshIndicator(
                    onRefresh: _load,
                    child: ListView(padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.sm, AppSpacing.lg, 96), children: [
                      for (final item in programs)
                        Builder(builder: (_) {
                          final program = Map<String, dynamic>.from(item);
                          return Padding(
                            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                            child: AppCard(
                              onTap: () => _open('/admin/study-programs/${program['id']}/edit'),
                              child: Row(children: [
                                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                  Text(program['code']?.toString() ?? '-', style: AppText.support.copyWith(color: AppColors.primary, fontWeight: FontWeight.w600)),
                                  Text(program['name']?.toString() ?? '-', style: AppText.cardHeading),
                                  const SizedBox(height: AppSpacing.xs),
                                  Text('${program['studentCount'] ?? 0} mahasiswa · ${program['courseCount'] ?? 0} MK', style: AppText.support),
                                ])),
                                IconButton(
                                  tooltip: 'Hapus prodi',
                                  icon: const Icon(Icons.delete_outline_rounded, color: AppColors.error),
                                  onPressed: () => _delete(program),
                                ),
                              ]),
                            ),
                          );
                        }),
                    ]),
                  ),
  );
}
