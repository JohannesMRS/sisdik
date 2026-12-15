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
import '../../core/widgets/meeting_link.dart';
import '../../services/attendance_service.dart';
import '../../services/student_service.dart';
import 'attendance_card.dart';
import '../../services/announcement_service.dart';
import '../announcements/class_announcements_section.dart';
import '../../core/formatters.dart';

/// Detail satu kelas yang diikuti mahasiswa: dosen, jadwal, dan tugas.
class StudentClassDetailScreen extends StatefulWidget {
  final String classId;
  // Dapat diganti saat pengujian.
  final StudentService? service;
  final AttendanceService? attendanceService;
  final AnnouncementService? announcementService;
  const StudentClassDetailScreen({super.key, required this.classId, this.service, this.attendanceService, this.announcementService});
  @override
  State<StudentClassDetailScreen> createState() => _StudentClassDetailScreenState();
}

class _StudentClassDetailScreenState extends State<StudentClassDetailScreen> {
  late final service = widget.service ?? StudentService();
  bool loading = true;
  String? error;
  Map<String, dynamic>? data;

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    setState(() { loading = true; error = null; });
    try { data = await service.getClassDetail(widget.classId); } on DioException catch (e) { error = ApiClient.mapError(e); }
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
      final course = Map<String, dynamic>.from(data!['course'] as Map? ?? {});
      final lecturerList = List<dynamic>.from(data!['lecturers'] as List? ?? []);
      final lecturers = lecturerList
          .map((l) => l['isCoordinator'] == true ? '${l['name']} (koordinator)' : '${l['name']}').join(', ');
      body = RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(AppSpacing.gutter, AppSpacing.s8, AppSpacing.gutter, AppSpacing.s32),
          children: [
            // Kepala tipografis tanpa latar berwarna.
            Text('${course['code'] ?? ''} · ${data!['classGroupName'] ?? ''}', style: AppText.data.copyWith(color: AppColors.inkMuted)),
            const SizedBox(height: AppSpacing.s4),
            Text(course['name']?.toString() ?? '', style: AppText.title),
            const SizedBox(height: AppSpacing.s16),
            KeyValueRow(flex: const [3, 2], children: [
              KeyValue(label: 'Dosen', value: lecturers.isEmpty ? '-' : lecturers),
              KeyValue(label: 'Beban & semester', value: '${course['credits']} SKS · Semester ${course['semester']}'),
            ]),
            // Fase 4B: buka profil dosen (kontak tampil bila mengampu kelas ini).
            Wrap(spacing: AppSpacing.s8, children: [
              for (final l in lecturerList.where((l) => l['id'] != null))
                TextButton.icon(
                  onPressed: () => context.push('/users/${l['id']}'),
                  icon: const Icon(Icons.person_outline_rounded, size: 18),
                  label: Text('Profil ${l['name']}'),
                ),
            ]),
            // Nilai akhir hanya dikirim server setelah disahkan Kaprodi.
            if (data!['finalGrade'] is Map) ...[
              const SizedBox(height: AppSpacing.s16),
              KeyValue(
                label: 'Nilai akhir',
                value: '${data!['finalGrade']['letter']}${data!['finalGrade']['score'] == null ? '' : ' · ${formatScore(data!['finalGrade']['score'])}'}',
                isData: true,
              ),
            ],
            if ((data!['meetingUrl'] ?? '').toString().isNotEmpty) ...[
              const SizedBox(height: AppSpacing.s16),
              MeetingLinkButton(url: data!['meetingUrl'].toString()),
            ],
            const SizedBox(height: AppSpacing.section),
            AttendanceSection(classId: widget.classId, service: widget.attendanceService),
            const SizedBox(height: AppSpacing.section),
            ClassAnnouncementsSection(
              classId: widget.classId,
              classLabel: '${course['code'] ?? ''} ${data!['classGroupName'] ?? ''}',
              service: widget.announcementService,
            ),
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
                      footer: Row(children: [
                        AssignmentStatus(status: status),
                        if (assignment['attachment'] != null) ...[
                          const SizedBox(width: AppSpacing.s8),
                          const Icon(Icons.attach_file_rounded, size: 16, color: AppColors.inkMuted, semanticLabel: 'Ada lampiran'),
                        ],
                      ]),
                    );
                  }),
              ]),
          ],
        ),
      );
    }

    return Scaffold(appBar: AppBar(title: const Text('Detail Kelas')), body: body);
  }
}

/// Baris jadwal: teks isi dengan angka tabular agar jam sejajar.
const _scheduleStyle = TextStyle(
  fontFamily: AppFonts.ui, fontSize: 16, height: 24 / 16, fontWeight: FontWeight.w500, color: AppColors.ink,
  fontFeatures: [FontFeature.tabularFigures()],
);
