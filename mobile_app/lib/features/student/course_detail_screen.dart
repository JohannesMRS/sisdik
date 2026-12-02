import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../core/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/assignment_row.dart';
import '../../core/widgets/key_value.dart';
import '../../core/widgets/list_group.dart';
import '../../core/widgets/error_state.dart';
import '../../core/widgets/skeleton_box.dart';
import '../../core/widgets/section_header.dart';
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
      body = const Padding(padding: EdgeInsets.all(AppSpacing.gutter), child: SkeletonCard());
    } else if (error != null) {
      body = ErrorState(message: error!, onRetry: _load);
    } else {
      final schedules = List<dynamic>.from(data!['schedules'] as List? ?? []);
      final assignments = List<dynamic>.from(data!['assignments'] as List? ?? []);
      body = RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(AppSpacing.gutter, AppSpacing.s8, AppSpacing.gutter, AppSpacing.s32),
          children: [
            // Kepala tipografis tanpa latar berwarna.
            Text(data!['code']?.toString() ?? '', style: AppText.data.copyWith(color: AppColors.inkMuted)),
            const SizedBox(height: AppSpacing.s4),
            Text(data!['name']?.toString() ?? '', style: AppText.title),
            const SizedBox(height: AppSpacing.s16),
            KeyValueRow(flex: const [3, 2], children: [
              KeyValue(label: 'Dosen', value: data!['lecturer']?.toString() ?? '-'),
              KeyValue(label: 'Beban & semester', value: '${data!['credits']} SKS · Semester ${data!['semester']}'),
            ]),
            const SizedBox(height: AppSpacing.section),
            const SectionHeader(title: 'Jadwal'),
            if (schedules.isEmpty)
              Text('Belum ada jadwal.', style: AppText.body.copyWith(color: AppColors.inkMuted))
            else
              ListGroup(children: [
                for (final item in schedules)
                  ListRow(title: Text(formatSchedule(Map<String, dynamic>.from(item)), style: _scheduleStyle)),
              ]),
            const SizedBox(height: AppSpacing.section),
            const SectionHeader(title: 'Tugas'),
            if (assignments.isEmpty)
              Text('Belum ada tugas.', style: AppText.body.copyWith(color: AppColors.inkMuted))
            else
              ListGroup(children: [
                for (final item in assignments)
                  Builder(builder: (_) {
                    final assignment = Map<String, dynamic>.from(item);
                    final deadline = parseDeadline(assignment['deadline']);
                    final status = assignment['status']?.toString();
                    return AssignmentRow(
                      onTap: () => context.push('/assignments/${assignment['id']}'),
                      title: assignment['title']?.toString() ?? '',
                      deadline: deadline,
                      // Layar ini menampilkan tanggal deadline saja (keputusan audit §8 no. 1).
                      deadlineLabel: 'Deadline: ${formatDate(deadline)}',
                      showTime: false,
                      urgent: AssignmentRow.isUrgent(deadline, status),
                      footer: AssignmentStatus(status: status),
                    );
                  }),
              ]),
          ],
        ),
      );
    }

    return Scaffold(appBar: AppBar(title: const Text('Detail Mata Kuliah')), body: body);
  }
}

/// Baris jadwal: teks isi dengan angka tabular agar jam sejajar.
const _scheduleStyle = TextStyle(
  fontFamily: AppFonts.ui, fontSize: 16, height: 24 / 16, fontWeight: FontWeight.w500, color: AppColors.ink,
  fontFeatures: [FontFeature.tabularFigures()],
);
