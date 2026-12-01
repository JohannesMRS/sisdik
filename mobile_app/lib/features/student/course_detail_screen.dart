import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../core/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/error_state.dart';
import '../../core/widgets/skeleton_box.dart';
import '../../core/widgets/section_header.dart';
import '../../core/widgets/info_tile.dart';
import '../../core/widgets/assignment_status.dart';
import '../../services/student_service.dart';
import '../../core/formatters.dart';

class CourseDetailScreen extends StatefulWidget {
  final String courseId;
  const CourseDetailScreen({super.key, required this.courseId});
  @override
  State<CourseDetailScreen> createState() => _CourseDetailScreenState();
}

class _CourseDetailScreenState extends State<CourseDetailScreen> {
  final service = StudentService();
  bool loading = true;
  String? error;
  Map<String, dynamic>? data;

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    setState(() { loading = true; error = null; });
    try { data = await service.getCourseDetail(widget.courseId); } on DioException catch (e) { error = ApiClient.mapError(e); }
    finally { if (mounted) setState(() => loading = false); }
  }

  @override
  Widget build(BuildContext context) {
    Widget body;
    if (loading) {
      body = const Padding(padding: EdgeInsets.all(AppSpacing.lg), child: SkeletonCard());
    } else if (error != null) {
      body = ErrorState(message: error!, onRetry: _load);
    } else {
      final schedules = List<dynamic>.from(data!['schedules'] as List? ?? []);
      final assignments = List<dynamic>.from(data!['assignments'] as List? ?? []);
      body = RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.sm, AppSpacing.lg, AppSpacing.xxl),
          children: [
            AppCard(
              color: AppColors.primaryLight,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(data!['code']?.toString() ?? '', style: AppText.support.copyWith(color: AppColors.primary, fontWeight: FontWeight.w600)),
                const SizedBox(height: AppSpacing.xs),
                Text(data!['name']?.toString() ?? '', style: AppText.pageHeading),
                const SizedBox(height: AppSpacing.md),
                InfoTile(label: 'Dosen', value: data!['lecturer']?.toString() ?? '-', icon: Icons.person_rounded),
                const SizedBox(height: AppSpacing.md),
                InfoTile(label: 'Beban & semester', value: '${data!['credits']} SKS · Semester ${data!['semester']}', icon: Icons.layers_rounded),
              ]),
            ),
            const SizedBox(height: AppSpacing.xl),
            const SectionHeader(title: 'Jadwal'),
            if (schedules.isEmpty) Text('Belum ada jadwal.', style: AppText.body.copyWith(color: AppColors.textSecondary)),
            for (final item in schedules)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                child: AppCard(child: Row(children: [
                  const Icon(Icons.event_rounded, color: AppColors.primary, size: 20),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(child: Text(formatSchedule(Map<String, dynamic>.from(item)), style: AppText.bodyMedium)),
                ])),
              ),
            const SizedBox(height: AppSpacing.xl),
            const SectionHeader(title: 'Tugas'),
            if (assignments.isEmpty) Text('Belum ada tugas.', style: AppText.body.copyWith(color: AppColors.textSecondary)),
            for (final item in assignments)
              Builder(builder: (_) {
                final assignment = Map<String, dynamic>.from(item);
                return Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.md),
                  child: AppCard(
                    onTap: () => context.push('/assignments/${assignment['id']}'),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(assignment['title']?.toString() ?? '', style: AppText.cardHeading),
                      const SizedBox(height: AppSpacing.sm),
                      Row(children: [
                        const Icon(Icons.schedule_rounded, size: 16, color: AppColors.textSecondary),
                        const SizedBox(width: AppSpacing.xs),
                        Text('Deadline: ${formatDate(parseDeadline(assignment['deadline']))}', style: AppText.support),
                      ]),
                      const SizedBox(height: AppSpacing.sm),
                      AssignmentStatus(status: assignment['status']?.toString()),
                    ]),
                  ),
                );
              }),
          ],
        ),
      );
    }

    return Scaffold(appBar: AppBar(title: const Text('Detail Mata Kuliah')), body: body);
  }
}
