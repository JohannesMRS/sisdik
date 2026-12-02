import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../core/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/list_group.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/error_state.dart';
import '../../core/widgets/skeleton_box.dart';
import '../../services/admin_service.dart';

/// Daftar mata kuliah dengan filter semester (chip) dan prodi (dropdown).
class CourseListScreen extends StatefulWidget {
  final AdminService? service;
  const CourseListScreen({super.key, this.service});
  @override
  State<CourseListScreen> createState() => _CourseListScreenState();
}

class _CourseListScreenState extends State<CourseListScreen> {
  late final service = widget.service ?? AdminService();
  bool loading = true;
  String? error;
  int? semester;
  String? programId;
  List<dynamic> programs = [];
  List<dynamic> courses = [];

  @override
  void initState() { super.initState(); _load(withPrograms: true); }

  Future<void> _load({bool withPrograms = false}) async {
    setState(() { loading = true; error = null; });
    try {
      if (withPrograms) programs = await service.getStudyPrograms();
      courses = await service.getCourses(semester: semester, studyProgramId: programId);
    } on DioException catch (e) {
      error = ApiClient.mapError(e);
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> _open(String location) async {
    await context.push(location);
    if (mounted) await _load();
  }

  Widget _list() {
    if (loading) return const Column(children: [SkeletonCard(), SizedBox(height: AppSpacing.s12), SkeletonCard()]);
    if (error != null) return ErrorState(message: error!, onRetry: _load);
    if (courses.isEmpty) {
      return const EmptyState(icon: Icons.menu_book_rounded, title: 'Belum ada mata kuliah.', description: 'Ubah filter atau tekan Tambah.');
    }
    return ListGroup(
      children: [
        for (final item in courses)
          Builder(
            builder: (_) {
              final course = Map<String, dynamic>.from(item);
              final program = course['studyProgram'] is Map ? course['studyProgram']['code'] : 'Umum';
              return ListRow(
                onTap: () => _open('/admin/courses/${course['id']}'),
                title: Text(course['name']?.toString() ?? '-'),
                subtitle: Text(
                  '${course['code']} · ${course['credits']} SKS · Semester ${course['semester']} · $program',
                  style: AppText.caption.copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
                ),
              );
            },
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Mata Kuliah')),
    floatingActionButton: FloatingActionButton.extended(onPressed: () => _open('/admin/courses/new'), icon: const Icon(Icons.add_rounded), label: const Text('Tambah')),
    body: RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(AppSpacing.gutter, AppSpacing.s8, AppSpacing.gutter, 96),
        children: [
          // Filter: chip semester lalu prodi; gaya dari chipTheme dan inputDecorationTheme.
          Wrap(
            spacing: AppSpacing.s8,
            runSpacing: AppSpacing.s8,
            children: [
              ChoiceChip(
                label: const Text('Semua'),
                selected: semester == null,
                onSelected: (_) {
                  setState(() => semester = null);
                  _load();
                },
              ),
              for (var value = 1; value <= 8; value++)
                ChoiceChip(
                  label: Text('$value'),
                  selected: semester == value,
                  onSelected: (_) {
                    setState(() => semester = value);
                    _load();
                  },
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.s16),
          DropdownButtonFormField<String?>(
            style: AppText.body,
            key: const Key('programFilter'),
            initialValue: programId,
            isExpanded: true,
            items: [
              const DropdownMenuItem<String?>(value: null, child: Text('Semua prodi')),
              for (final program in programs) DropdownMenuItem<String?>(value: program['id'].toString(), child: Text(program['code'].toString())),
            ],
            onChanged: (value) {
              setState(() => programId = value);
              _load();
            },
          ),
          const SizedBox(height: AppSpacing.s24),
          _list(),
        ],
      ),
    ),
  );
}
