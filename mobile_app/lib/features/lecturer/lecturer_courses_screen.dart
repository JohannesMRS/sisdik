import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../core/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/list_group.dart';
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
      ? ListView(padding: const EdgeInsets.all(AppSpacing.gutter), children: const [SkeletonCard(), SizedBox(height: AppSpacing.s12), SkeletonCard()])
      : error != null
        ? ErrorState(message: error!, onRetry: _load)
        : courses.isEmpty
          ? const EmptyState(icon: Icons.menu_book_rounded, title: 'Belum ada mata kuliah yang diampu.', description: '')
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(padding: const EdgeInsets.fromLTRB(AppSpacing.gutter, AppSpacing.s8, AppSpacing.gutter, AppSpacing.s32), children: [
                ListGroup(children: [
                  for (final item in courses)
                    Builder(builder: (_) {
                      final course = Map<String, dynamic>.from(item);
                      final schedules = List<dynamic>.from(course['schedules'] as List? ?? []);
                      return ListRow(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        onTap: () => context.push('/lecturer/courses/${course['id']}'),
                        title: Text(course['name']?.toString() ?? ''),
                        subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('${course['code'] ?? ''} · ${course['credits']} SKS · Semester ${course['semester']}', style: AppText.dataCaption),
                          const SizedBox(height: AppSpacing.s4),
                          if (schedules.isEmpty)
                            const Text('Belum ada jadwal.')
                          else
                            for (final scheduleItem in schedules) Text(formatSchedule(Map<String, dynamic>.from(scheduleItem))),
                        ]),
                      );
                    }),
                ]),
              ]),
            ),
  );
}
