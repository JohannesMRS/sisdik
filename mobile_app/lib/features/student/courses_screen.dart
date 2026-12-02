import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../core/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/list_group.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/error_state.dart';
import '../../core/widgets/skeleton_box.dart';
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
      ? ListView(padding: const EdgeInsets.all(AppSpacing.gutter), children: const [SkeletonCard(), SizedBox(height: AppSpacing.s12), SkeletonCard()])
      : error != null
        ? ErrorState(message: error!, onRetry: _load)
        : semesters.isEmpty
          ? const EmptyState(icon: Icons.menu_book_rounded, title: 'Belum ada mata kuliah yang diambil.', description: '')
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(padding: const EdgeInsets.fromLTRB(AppSpacing.gutter, AppSpacing.s8, AppSpacing.gutter, AppSpacing.s32), children: [
                for (final semesterItem in semesters)
                  Builder(builder: (_) {
                    final semester = Map<String, dynamic>.from(semesterItem);
                    final courses = List<dynamic>.from(semester['courses'] as List);
                    final term = semester['academicTerm']?.toString() ?? '';
                    return Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.s24),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        // Label kelompok: semester + tahun akademik dalam satu baris.
                        Padding(
                          padding: const EdgeInsets.only(bottom: AppSpacing.s8),
                          child: Wrap(spacing: AppSpacing.s8, crossAxisAlignment: WrapCrossAlignment.center, children: [
                            Semantics(header: true, child: Text('Semester ${semester['semester']}', style: AppText.heading)),
                            if (term.isNotEmpty) Text(term, style: AppText.caption),
                          ]),
                        ),
                        ListGroup(children: [
                          for (final courseItem in courses)
                            Builder(builder: (_) {
                              final course = Map<String, dynamic>.from(courseItem);
                              return ListRow(
                                title: Text(course['name']?.toString() ?? ''),
                                subtitle: Text('${course['code'] ?? ''} · ${course['credits']} SKS', style: AppText.dataCaption),
                                onTap: () => context.push('/courses/${course['id']}'),
                              );
                            }),
                        ]),
                      ]),
                    );
                  }),
              ]),
            ),
  );
}
