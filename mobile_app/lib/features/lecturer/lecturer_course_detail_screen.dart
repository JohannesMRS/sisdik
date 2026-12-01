import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../core/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/error_state.dart';
import '../../core/widgets/primary_button.dart';
import '../../core/widgets/skeleton_box.dart';
import '../../services/lecturer_service.dart';
import '../../core/formatters.dart';

class LecturerCourseDetailScreen extends StatefulWidget {
  final String courseId;
  const LecturerCourseDetailScreen({super.key, required this.courseId});
  @override
  State<LecturerCourseDetailScreen> createState() => _LecturerCourseDetailScreenState();
}

class _LecturerCourseDetailScreenState extends State<LecturerCourseDetailScreen> {
  final service = LecturerService();
  bool loading = true;
  String? error;
  Map<String, dynamic>? course;

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    setState(() { loading = true; error = null; });
    try { course = await service.getCourseAssignments(widget.courseId); }
    on DioException catch (e) { error = ApiClient.mapError(e); }
    finally { if (mounted) setState(() => loading = false); }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(course?['name']?.toString() ?? 'Detail Mata Kuliah')),
    body: loading
      ? const Padding(padding: EdgeInsets.all(16), child: SkeletonCard())
      : error != null
        ? ErrorState(message: error!, onRetry: _load)
        : course == null
          ? const EmptyState(title: 'Mata kuliah tidak tersedia.', description: '')
          : ListView(padding: const EdgeInsets.all(16), children: [
              Text('${course!['code']} · ${course!['name']}', style: const TextStyle(fontFamily: 'Manrope', fontSize: 20, fontWeight: FontWeight.w700)),
              Text('${course!['credits']} SKS · Semester ${course!['semester']}'),
              const SizedBox(height: 16),
              const Text('Jadwal', style: TextStyle(fontFamily: 'Manrope', fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              Builder(builder: (_) {
                final schedules = List<dynamic>.from(course!['schedules'] as List? ?? []);
                return schedules.isEmpty
                  ? const Text('Belum ada jadwal.')
                  : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [for (final item in schedules) Text(formatSchedule(Map<dynamic, dynamic>.from(item)))]);
              }),
              const SizedBox(height: 20),
              const Text('Tugas', style: TextStyle(fontFamily: 'Manrope', fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              Builder(builder: (_) {
                final assignments = List<dynamic>.from(course!['assignments'] as List? ?? []);
                if (assignments.isEmpty) return const Text('Belum ada tugas untuk mata kuliah ini.');
                return Column(children: [for (final item in assignments)
                  Builder(builder: (_) {
                    final assignment = Map<String, dynamic>.from(item);
                    return Padding(padding: const EdgeInsets.only(bottom: 12), child: AppCard(
                      onTap: () async {
                        // Muat ulang setelah kembali: tugas bisa diubah atau dihapus di layar pengumpulan.
                        await context.push('/lecturer/submissions/${assignment['id']}');
                        if (mounted) await _load();
                      },
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(assignment['title']?.toString() ?? '', style: const TextStyle(fontWeight: FontWeight.w700)),
                        Text('Deadline: ${formatDateTime(parseDeadline(assignment['deadline']))}'),
                        Text('${assignment['submissionCount']} pengumpulan', style: const TextStyle(color: AppTheme.accent)),
                      ]),
                    ));
                  })]);
              }),
              const SizedBox(height: 12),
              PrimaryButton(label: 'Buat Tugas', onPressed: () async {
                await context.push('/lecturer/courses/${widget.courseId}/assignments/create');
                if (mounted) await _load();
              }),
            ]),
  );
}
