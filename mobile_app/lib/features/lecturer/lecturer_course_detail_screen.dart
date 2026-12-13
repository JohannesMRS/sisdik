import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../core/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/assignment_row.dart';
import '../../core/widgets/list_group.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/error_state.dart';
import '../../core/widgets/primary_button.dart';
import '../../core/widgets/skeleton_box.dart';
import '../../core/widgets/status_text.dart';
import '../../core/widgets/section_header.dart';
import '../../services/lecturer_service.dart';
import '../../core/formatters.dart';

/// Detail satu kelas (MK × rombel × periode) beserta tugasnya.
class LecturerClassDetailScreen extends StatefulWidget {
  final String classId;
  // Dapat diganti saat pengujian.
  final LecturerService? service;
  const LecturerClassDetailScreen({super.key, required this.classId, this.service});
  @override
  State<LecturerClassDetailScreen> createState() => _LecturerClassDetailScreenState();
}

class _LecturerClassDetailScreenState extends State<LecturerClassDetailScreen> {
  late final service = widget.service ?? LecturerService();
  bool loading = true;
  String? error;
  Map<String, dynamic>? course;

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    setState(() { loading = true; error = null; });
    try { course = await service.getClass(widget.classId); }
    on DioException catch (e) { error = ApiClient.mapError(e); }
    finally { if (mounted) setState(() => loading = false); }
  }

  Map<String, dynamic> get _course => Map<String, dynamic>.from(course?['course'] as Map? ?? {});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Detail Kelas')),
    body: loading
      ? const Padding(padding: EdgeInsets.all(AppSpacing.gutter), child: SkeletonCard())
      : error != null
        ? ErrorState(message: error!, onRetry: _load)
        : course == null
          ? const EmptyState(title: 'Kelas tidak tersedia.', description: '')
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(padding: const EdgeInsets.fromLTRB(AppSpacing.gutter, AppSpacing.s8, AppSpacing.gutter, AppSpacing.s32), children: [
                // Kepala tipografis tanpa latar berwarna.
                Text('${_course['code'] ?? ''} · ${course!['classGroupName'] ?? ''}', style: AppText.data.copyWith(color: AppColors.inkMuted)),
                const SizedBox(height: AppSpacing.s4),
                Text(_course['name']?.toString() ?? '', style: AppText.title),
                const SizedBox(height: AppSpacing.s8),
                Text('${_course['credits']} SKS · Semester ${_course['semester']} · ${course!['memberCount'] ?? 0} mahasiswa', style: AppText.body.copyWith(color: AppColors.inkMuted)),
                const SizedBox(height: AppSpacing.section),
                const SectionHeader(title: 'Dosen pengampu'),
                ListGroup(children: [
                  for (final item in List<dynamic>.from(course!['lecturers'] as List? ?? []))
                    ListRow(
                      title: Text(item['name']?.toString() ?? ''),
                      trailing: item['isCoordinator'] == true ? const StatusText(text: 'Koordinator', icon: Icons.star_rounded, color: AppColors.navy) : null,
                    ),
                ]),
                const SizedBox(height: AppSpacing.section),
                const SectionHeader(title: 'Jadwal'),
                Builder(builder: (_) {
                  final schedules = List<dynamic>.from(course!['schedules'] as List? ?? []);
                  if (schedules.isEmpty) return Text('Belum ada jadwal.', style: AppText.body.copyWith(color: AppColors.inkMuted));
                  return ListGroup(children: [
                    for (final item in schedules)
                      ListRow(title: Text(formatSchedule(Map<dynamic, dynamic>.from(item)), style: AppText.bodyMedium.copyWith(fontFeatures: const [FontFeature.tabularFigures()]))),
                  ]);
                }),
                const SizedBox(height: AppSpacing.section),
                SectionHeader(
                  title: 'Tugas',
                  actionLabel: 'Buat Tugas',
                  onAction: () async {
                    await context.push('/lecturer/classes/${widget.classId}/assignments/create');
                    if (mounted) await _load();
                  },
                ),
                Builder(builder: (_) {
                  final assignments = List<dynamic>.from(course!['assignments'] as List? ?? []);
                  if (assignments.isEmpty) return Text('Belum ada tugas untuk kelas ini.', style: AppText.body.copyWith(color: AppColors.inkMuted));
                  return ListGroup(children: [
                    for (final item in assignments)
                      Builder(builder: (_) {
                        final assignment = Map<String, dynamic>.from(item);
                        final deadline = parseDeadline(assignment['deadline']);
                        return AssignmentRow(
                          onTap: () async {
                            // Muat ulang setelah kembali: tugas bisa diubah atau dihapus di layar pengumpulan.
                            await context.push('/lecturer/submissions/${assignment['id']}');
                            if (mounted) await _load();
                          },
                          title: assignment['title']?.toString() ?? '',
                          deadline: deadline,
                          deadlineLabel: 'Deadline: ${formatDateTime(deadline)}',
                          footer: StatusText(
                            text: '${assignment['submissionCount']} pengumpulan${assignment['attachment'] == null ? '' : ' · ${assignment['attachment']['filename']}'}',
                            icon: assignment['attachment'] == null ? Icons.assignment_turned_in_outlined : Icons.attach_file_rounded,
                            color: AppColors.inkMuted,
                          ),
                        );
                      }),
                  ]);
                }),
                const SizedBox(height: AppSpacing.s24),
                PrimaryButton(label: 'Buat Tugas', icon: Icons.add_rounded, onPressed: () async {
                  await context.push('/lecturer/classes/${widget.classId}/assignments/create');
                  if (mounted) await _load();
                }),
              ]),
            ),
  );
}
