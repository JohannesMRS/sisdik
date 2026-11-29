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
    appBar: AppBar(title: const Text('Courses')),
    body: loading
      ? ListView(padding: const EdgeInsets.all(16), children: const [SkeletonCard(), SizedBox(height: 12), SkeletonCard()])
      : error != null
        ? ErrorState(message: error!, onRetry: _load)
        : courses.isEmpty
          ? const EmptyState(title: 'Belum ada mata kuliah yang diampu.', description: '')
          : ListView(padding: const EdgeInsets.all(16), children: [
              for (final item in courses)
                Builder(builder: (_) {
                  final course = Map<String, dynamic>.from(item);
                  final schedules = List<dynamic>.from(course['schedules'] as List? ?? []);
                  return Padding(padding: const EdgeInsets.only(bottom: 12), child: AppCard(
                    onTap: () => context.push('/lecturer/courses/${course['id']}'),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(course['code']?.toString() ?? '', style: const TextStyle(color: AppTheme.accent, fontWeight: FontWeight.w600)),
                      const SizedBox(height: 4),
                      Text(course['name']?.toString() ?? '', style: const TextStyle(fontFamily: 'Manrope', fontWeight: FontWeight.w700)),
                      Text('${course['credits']} SKS · Semester ${course['semester']}'),
                      if (schedules.isEmpty) const Text('Belum ada jadwal.')
                      else for (final scheduleItem in schedules)
                        Builder(builder: (_) {
                          final schedule = Map<String, dynamic>.from(scheduleItem);
                          return Text('${schedule['dayOfWeek']} · ${schedule['startTime']}–${schedule['endTime']} · ${schedule['room'] ?? '-'}', style: const TextStyle(color: AppTheme.textSecondary));
                        }),
                    ]),
                  ));
                }),
            ]),
  );
}
