import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../core/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/error_state.dart';
import '../../core/widgets/skeleton_box.dart';
import '../../services/admin_service.dart';
import 'admin_widgets.dart';

/// Tab Kelola: empat kotak menu (Mahasiswa, Dosen, Prodi, Mata Kuliah) beserta jumlahnya.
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

  Widget _tile(IconData icon, String label, String count, String location) => AppCard(
    onTap: () => _open(location),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
      AdminIconBox(icon: icon),
      const SizedBox(height: AppSpacing.md),
      Text(label, style: AppText.cardHeading),
      Text(count, style: AppText.support),
    ]),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Kelola')),
    body: loading
        ? ListView(padding: const EdgeInsets.all(AppSpacing.lg), children: const [SkeletonCard(), SizedBox(height: AppSpacing.md), SkeletonCard()])
        : error != null
            ? ErrorState(message: error!, onRetry: _load)
            : RefreshIndicator(
                onRefresh: _load,
                child: GridView.count(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  crossAxisCount: 2,
                  mainAxisSpacing: AppSpacing.md,
                  crossAxisSpacing: AppSpacing.md,
                  childAspectRatio: 1.1,
                  children: [
                    _tile(Icons.school_rounded, 'Mahasiswa', '${summary['students'] ?? 0} aktif', '/admin/students'),
                    _tile(Icons.person_rounded, 'Dosen', '${summary['lecturers'] ?? 0} aktif', '/admin/lecturers'),
                    _tile(Icons.account_balance_rounded, 'Prodi', '${summary['studyPrograms'] ?? 0} prodi', '/admin/study-programs'),
                    _tile(Icons.menu_book_rounded, 'Mata Kuliah', '${summary['courses'] ?? 0} MK', '/admin/courses'),
                  ],
                ),
              ),
  );
}
