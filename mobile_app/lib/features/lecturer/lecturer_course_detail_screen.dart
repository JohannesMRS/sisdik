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
import '../../core/widgets/app_bottom_sheet.dart';
import '../../core/widgets/meeting_link.dart';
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

  Future<void> _editMeetingUrl() async {
    final current = course?['meetingUrl']?.toString();
    final saved = await AppBottomSheet.show<bool>(context, title: 'Link pertemuan',
      child: _MeetingUrlSheet(classId: widget.classId, initialUrl: current, service: service));
    if (saved == true && mounted) await _load();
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
                SectionHeader(title: 'Pertemuan daring', actionLabel: course!['meetingUrl'] == null ? 'Tambah link' : 'Ubah', onAction: _editMeetingUrl),
                if (course!['meetingUrl'] == null)
                  Text('Belum ada link pertemuan.', style: AppText.body.copyWith(color: AppColors.inkMuted))
                else
                  MeetingLinkButton(url: course!['meetingUrl'].toString()),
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

/// Isi sheet link pertemuan. Controller dimiliki widget ini dan baru dibuang setelah sheet benar-benar
/// hilang (bukan saat animasi tutup masih berjalan), sehingga tidak memicu `_dependents.isEmpty`.
class _MeetingUrlSheet extends StatefulWidget {
  final String classId;
  final String? initialUrl;
  final LecturerService service;
  const _MeetingUrlSheet({required this.classId, required this.initialUrl, required this.service});
  @override
  State<_MeetingUrlSheet> createState() => _MeetingUrlSheetState();
}

class _MeetingUrlSheetState extends State<_MeetingUrlSheet> {
  late final controller = TextEditingController(text: widget.initialUrl ?? '');
  bool saving = false;
  String? error;

  @override
  void dispose() { controller.dispose(); super.dispose(); }

  Future<void> _submit(String? value) async {
    setState(() { saving = true; error = null; });
    try {
      await widget.service.setMeetingUrl(widget.classId, value);
      if (mounted) Navigator.of(context).pop(true);
    } on DioException catch (e) {
      if (mounted) setState(() { error = ApiClient.mapError(e); saving = false; });
    }
  }

  void _save() {
    final value = controller.text.trim();
    if (!value.startsWith('https://')) {
      setState(() => error = 'Link harus diawali https://');
      return;
    }
    _submit(value);
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.gutter),
    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      TextField(
        key: const Key('meetingUrlField'),
        controller: controller,
        enabled: !saving,
        keyboardType: TextInputType.url,
        decoration: InputDecoration(hintText: 'https://meet.google.com/…', errorText: error),
      ),
      const SizedBox(height: AppSpacing.s12),
      PrimaryButton(label: 'Simpan', icon: Icons.check_rounded, loading: saving, onPressed: saving ? null : _save),
      if ((widget.initialUrl ?? '').isNotEmpty)
        TextButton(onPressed: saving ? null : () => _submit(null), child: const Text('Hapus link')),
    ]),
  );
}
