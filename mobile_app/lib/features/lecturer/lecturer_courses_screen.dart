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

class LecturerCoursesScreen extends StatefulWidget {
  const LecturerCoursesScreen({super.key});
  @override
  State<LecturerCoursesScreen> createState() => _LecturerCoursesScreenState();
}

class _LecturerCoursesScreenState extends State<LecturerCoursesScreen> {
  final service = LecturerService();
  bool loading = true;
  String? error;
  List<dynamic> courses = [];

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    setState(() { loading = true; error = null; });
    try { courses = await service.getCourses(); }
    on DioException catch (e) { error = ApiClient.mapError(e); }
    finally { if (mounted) setState(() => loading = false); }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Mata Kuliah Diampu')),
    body: loading
      ? ListView(padding: const EdgeInsets.all(AppSpacing.lg), children: const [SkeletonCard(), SizedBox(height: AppSpacing.md), SkeletonCard()])
      : error != null
        ? ErrorState(message: error!, onRetry: _load)
        : courses.isEmpty
          ? const EmptyState(icon: Icons.menu_book_rounded, title: 'Belum ada mata kuliah yang diampu.', description: '')
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.sm, AppSpacing.lg, AppSpacing.xxl), children: [
                for (final item in courses)
                  Builder(builder: (_) {
                    final course = Map<String, dynamic>.from(item);
                    final schedules = List<dynamic>.from(course['schedules'] as List? ?? []);
                    return Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.md),
                      child: AppCard(
                        onTap: () => context.push('/lecturer/courses/${course['id']}'),
                        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(color: AppColors.primaryLight, borderRadius: BorderRadius.circular(12)),
                            child: const Icon(Icons.auto_stories_rounded, color: AppColors.primary),
                          ),
                          const SizedBox(width: AppSpacing.md),
                          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(course['name']?.toString() ?? '', style: AppText.cardHeading),
                            const SizedBox(height: 2),
                            Text('${course['code'] ?? ''} · ${course['credits']} SKS · Semester ${course['semester']}', style: AppText.support),
                            const SizedBox(height: AppSpacing.sm),
                            if (schedules.isEmpty)
                              Text('Belum ada jadwal.', style: AppText.support)
                            else
                              for (final scheduleItem in schedules)
                                Padding(
                                  padding: const EdgeInsets.only(top: 2),
                                  child: Row(children: [
                                    const Icon(Icons.event_rounded, size: 14, color: AppColors.textSecondary),
                                    const SizedBox(width: AppSpacing.xs),
                                    Expanded(child: Text(formatSchedule(Map<String, dynamic>.from(scheduleItem)), style: AppText.support)),
                                  ]),
                                ),
                          ])),
                          const Icon(Icons.chevron_right_rounded, color: AppColors.textSecondary),
                        ]),
                      ),
                    );
                  }),
              ]),
            ),
  );
}
