import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../core/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/error_state.dart';
import '../../core/widgets/skeleton_box.dart';
import '../../services/lecturer_service.dart';
import '../../core/formatters.dart';

class LecturerHomeScreen extends StatefulWidget {
  const LecturerHomeScreen({super.key});
  @override
  State<LecturerHomeScreen> createState() => _LecturerHomeScreenState();
}

class _LecturerHomeScreenState extends State<LecturerHomeScreen> {
  final service = LecturerService();
  bool loading = true;
  String? error;
  List<dynamic> assignments = [];

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    setState(() { loading = true; error = null; });
    try { assignments = await service.getHomeAssignments(); }
    on DioException catch (e) { error = ApiClient.mapError(e); }
    finally { if (mounted) setState(() => loading = false); }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Home')),
    body: loading
      ? ListView(padding: const EdgeInsets.all(16), children: const [SkeletonCard(), SizedBox(height: 12), SkeletonCard()])
      : error != null
        ? ErrorState(message: error!, onRetry: _load)
        : assignments.isEmpty
          ? const EmptyState(title: 'Belum ada tugas yang dibuat.', description: 'Buat tugas dari mata kuliah yang Anda ampu.')
          : ListView(padding: const EdgeInsets.all(16), children: [
              for (final item in assignments)
                Builder(builder: (_) {
                  final row = Map<String, dynamic>.from(item);
                  return Padding(padding: const EdgeInsets.only(bottom: 12), child: AppCard(
                    onTap: () async {
                      // Muat ulang setelah kembali: tugas bisa diubah atau dihapus di layar pengumpulan.
                      await context.push('/lecturer/submissions/${row['id']}');
                      if (mounted) await _load();
                    },
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('${row['courseCode']} · ${row['courseName']}', style: const TextStyle(color: AppTheme.textSecondary)),
                      const SizedBox(height: 6),
                      Text(row['title']?.toString() ?? '', style: const TextStyle(fontFamily: 'Manrope', fontWeight: FontWeight.w700)),
                      const SizedBox(height: 6),
                      Text('Deadline: ${formatDateTime(parseDeadline(row['deadline']))}'),
                      Text('${row['submissionCount']} pengumpulan', style: const TextStyle(color: AppTheme.accent)),
                    ]),
                  ));
                }),
            ]),
  );
}
