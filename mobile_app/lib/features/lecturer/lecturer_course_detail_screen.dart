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
import '../../core/widgets/status_text.dart';
import '../../core/widgets/section_header.dart';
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
    appBar: AppBar(title: const Text('Detail Mata Kuliah')),
    body: loading
      ? const Padding(padding: EdgeInsets.all(AppSpacing.lg), child: SkeletonCard())
      : error != null
        ? ErrorState(message: error!, onRetry: _load)
        : course == null
          ? const EmptyState(title: 'Mata kuliah tidak tersedia.', description: '')
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.sm, AppSpacing.lg, AppSpacing.xxl), children: [
                AppCard(
                  color: AppColors.primaryLight,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(course!['code']?.toString() ?? '', style: AppText.support.copyWith(color: AppColors.primary, fontWeight: FontWeight.w600)),
                    const SizedBox(height: AppSpacing.xs),
                    Text(course!['name']?.toString() ?? '', style: AppText.pageHeading),
                    const SizedBox(height: AppSpacing.sm),
                    Text('${course!['credits']} SKS · Semester ${course!['semester']}', style: AppText.body.copyWith(color: AppColors.primaryDark)),
                  ]),
                ),
                const SizedBox(height: AppSpacing.xl),
                const SectionHeader(title: 'Jadwal'),
                Builder(builder: (_) {
                  final schedules = List<dynamic>.from(course!['schedules'] as List? ?? []);
                  if (schedules.isEmpty) return Text('Belum ada jadwal.', style: AppText.body.copyWith(color: AppColors.textSecondary));
                  return Column(children: [
                    for (final item in schedules)
                      Padding(
                        padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                        child: AppCard(child: Row(children: [
                          const Icon(Icons.event_rounded, color: AppColors.primary, size: 20),
                          const SizedBox(width: AppSpacing.md),
                          Expanded(child: Text(formatSchedule(Map<dynamic, dynamic>.from(item)), style: AppText.bodyMedium)),
                        ])),
                      ),
                  ]);
                }),
                const SizedBox(height: AppSpacing.xl),
                SectionHeader(
                  title: 'Tugas',
                  actionLabel: 'Buat Tugas',
                  onAction: () async {
                    await context.push('/lecturer/courses/${widget.courseId}/assignments/create');
                    if (mounted) await _load();
                  },
                ),
                Builder(builder: (_) {
                  final assignments = List<dynamic>.from(course!['assignments'] as List? ?? []);
                  if (assignments.isEmpty) return Text('Belum ada tugas untuk mata kuliah ini.', style: AppText.body.copyWith(color: AppColors.textSecondary));
                  return Column(children: [
                    for (final item in assignments)
                      Builder(builder: (_) {
                        final assignment = Map<String, dynamic>.from(item);
                        return Padding(
                          padding: const EdgeInsets.only(bottom: AppSpacing.md),
                          child: AppCard(
                            onTap: () async {
                              // Muat ulang setelah kembali: tugas bisa diubah atau dihapus di layar pengumpulan.
                              await context.push('/lecturer/submissions/${assignment['id']}');
                              if (mounted) await _load();
                            },
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(assignment['title']?.toString() ?? '', style: AppText.cardHeading),
                              const SizedBox(height: AppSpacing.sm),
                              Row(children: [
                                const Icon(Icons.schedule_rounded, size: 16, color: AppColors.textSecondary),
                                const SizedBox(width: AppSpacing.xs),
                                Expanded(child: Text('Deadline: ${formatDateTime(parseDeadline(assignment['deadline']))}', style: AppText.support)),
                              ]),
                              const SizedBox(height: AppSpacing.sm),
                              StatusText(text: '${assignment['submissionCount']} pengumpulan', icon: Icons.assignment_turned_in_rounded, color: AppColors.primary),
                            ]),
                          ),
                        );
                      }),
                  ]);
                }),
                const SizedBox(height: AppSpacing.md),
                PrimaryButton(label: 'Buat Tugas', icon: Icons.add_rounded, onPressed: () async {
                  await context.push('/lecturer/courses/${widget.courseId}/assignments/create');
                  if (mounted) await _load();
                }),
              ]),
            ),
  );
}
