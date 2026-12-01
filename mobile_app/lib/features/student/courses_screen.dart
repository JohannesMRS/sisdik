import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../core/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/error_state.dart';
import '../../core/widgets/skeleton_box.dart';
import '../../core/widgets/section_header.dart';
import '../../services/student_service.dart';

class CoursesScreen extends StatefulWidget {
  const CoursesScreen({super.key});
  @override
  State<CoursesScreen> createState() => _CoursesScreenState();
}

class _CoursesScreenState extends State<CoursesScreen> {
  final service = StudentService();
  bool loading = true;
  String? error;
  List<dynamic> semesters = [];

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    setState(() { loading = true; error = null; });
    try { semesters = await service.getCourses(); } on DioException catch (e) { error = ApiClient.mapError(e); }
    finally { if (mounted) setState(() => loading = false); }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Mata Kuliah')),
    body: loading
      ? ListView(padding: const EdgeInsets.all(AppSpacing.lg), children: const [SkeletonCard(), SizedBox(height: AppSpacing.md), SkeletonCard()])
      : error != null
        ? ErrorState(message: error!, onRetry: _load)
        : semesters.isEmpty
          ? const EmptyState(icon: Icons.menu_book_rounded, title: 'Belum ada mata kuliah yang diambil.', description: '')
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.sm, AppSpacing.lg, AppSpacing.xxl), children: [
                for (final semesterItem in semesters)
                  Builder(builder: (_) {
                    final semester = Map<String, dynamic>.from(semesterItem);
                    final courses = List<dynamic>.from(semester['courses'] as List);
                    return Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.xl),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        SectionHeader(title: 'Semester ${semester['semester']}'),
                        if ((semester['academicTerm']?.toString() ?? '').isNotEmpty)
                          Padding(padding: const EdgeInsets.only(bottom: AppSpacing.md), child: Text(semester['academicTerm'].toString(), style: AppText.support)),
                        AppCard(
                          padding: EdgeInsets.zero,
                          child: Column(children: [
                            for (final (index, courseItem) in courses.indexed) ...[
                              if (index > 0) const Divider(indent: AppSpacing.lg, endIndent: AppSpacing.lg),
                              Builder(builder: (_) {
                                final course = Map<String, dynamic>.from(courseItem);
                                return ListTile(
                                  contentPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.xs),
                                  leading: Container(
                                    width: 44,
                                    height: 44,
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(color: AppColors.primaryLight, borderRadius: BorderRadius.circular(12)),
                                    child: const Icon(Icons.auto_stories_rounded, color: AppColors.primary),
                                  ),
                                  title: Text(course['name']?.toString() ?? '', style: AppText.cardHeading),
                                  subtitle: Text('${course['code'] ?? ''} · ${course['credits']} SKS', style: AppText.support),
                                  trailing: const Icon(Icons.chevron_right_rounded, color: AppColors.textSecondary),
                                  onTap: () => context.push('/courses/${course['id']}'),
                                );
                              }),
                            ],
                          ]),
                        ),
                      ]),
                    );
                  }),
              ]),
            ),
  );
}
