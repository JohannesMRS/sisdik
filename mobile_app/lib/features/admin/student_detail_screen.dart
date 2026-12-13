import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../core/api_client.dart';
import '../../core/formatters.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/list_group.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/error_state.dart';
import '../../core/widgets/section_header.dart';
import '../../core/widgets/skeleton_box.dart';
import '../../services/admin_service.dart';
import 'account_actions.dart';
import 'student_form_screen.dart' show studentStatusLabels;

/// Detail mahasiswa: data akun, MK per semester, dan aksi akun.
class StudentDetailScreen extends StatefulWidget {
  final String studentId;
  final AdminService? service;
  const StudentDetailScreen({super.key, required this.studentId, this.service});
  @override
  State<StudentDetailScreen> createState() => _StudentDetailScreenState();
}

class _StudentDetailScreenState extends State<StudentDetailScreen> {
  late final service = widget.service ?? AdminService();
  bool loading = true;
  String? error;
  Map<String, dynamic>? student;

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    setState(() { loading = true; error = null; });
    try { student = await service.getStudent(widget.studentId); }
    on DioException catch (e) { error = ApiClient.mapError(e); }
    finally { if (mounted) setState(() => loading = false); }
  }

  Future<void> _openSemester(int semester) async {
    await context.push('/admin/students/${widget.studentId}/semesters/$semester');
    if (mounted) await _load();
  }

  /// Semester berikutnya yang belum diatur (untuk tombol Atur semester).
  int _nextSemester(List<dynamic> semesters) {
    final used = semesters.map((group) => (group as Map)['semester'] as int).toSet();
    for (var semester = 1; semester <= 8; semester++) {
      if (!used.contains(semester)) return semester;
    }
    return 8;
  }

  @override
  Widget build(BuildContext context) {
    final data = student;
    return Scaffold(
      appBar: AppBar(title: const Text('Detail Mahasiswa')),
      body: loading
          ? ListView(
              padding: const EdgeInsets.all(AppSpacing.gutter),
              children: const [
                SkeletonCard(),
                SizedBox(height: AppSpacing.s12),
                SkeletonCard(),
              ],
            )
          : error != null || data == null
          ? ErrorState(message: error ?? 'Data tidak ditemukan.', onRetry: _load)
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(AppSpacing.gutter, AppSpacing.s8, AppSpacing.gutter, AppSpacing.s32),
                children: [
                  Text(data['name']?.toString() ?? '-', style: AppText.title),
                  const SizedBox(height: AppSpacing.s4),
                  Text(
                    '${data['nim']} · ${data['studyProgram'] is Map ? data['studyProgram']['code'] : '-'} · ${data['isActive'] == false ? 'Akun nonaktif' : 'Akun aktif'}',
                    style: AppText.caption.copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
                  ),
                  const SizedBox(height: AppSpacing.s4),
                  Text(
                    [
                      data['classGroup'] is Map ? data['classGroup']['name'] : 'Tanpa rombel',
                      data['semester'] == null ? 'Semester -' : 'Semester ${data['semester']}',
                      studentStatusLabels[data['status']] ?? 'Aktif',
                      // IPK hanya tampil; dihitung dari nilai dosen.
                      'IPK ${formatGpa(data['gpa'])}',
                    ].join(' · '),
                    style: AppText.caption.copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
                  ),
                  const SizedBox(height: AppSpacing.section),
                  SectionHeader(title: 'Mata kuliah', actionLabel: 'Atur semester', onAction: () => _openSemester(_nextSemester(List<dynamic>.from(data['semesters'] ?? const [])))),
                  if ((data['semesters'] as List? ?? const []).isEmpty)
                    const EmptyState(icon: Icons.menu_book_rounded, title: 'Belum ada mata kuliah.', description: 'Tekan Atur semester untuk memilih mata kuliah.')
                  else
                    ListGroup(
                      children: [
                        for (final item in data['semesters'] as List)
                          Builder(
                            builder: (_) {
                              final group = Map<String, dynamic>.from(item);
                              return ListRow(
                                onTap: () => _openSemester(group['semester'] as int),
                                title: Text('Semester ${group['semester']}'),
                                subtitle: Text(
                                  '${group['academicTerm']} · ${group['courseCount']} MK · ${group['credits']} SKS',
                                  style: AppText.caption.copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
                                ),
                              );
                            },
                          ),
                      ],
                    ),
                  const SizedBox(height: AppSpacing.section),
                  AccountActions(
                    userId: widget.studentId,
                    name: data['name']?.toString() ?? '',
                    identifierLabel: 'NIM',
                    isActive: data['isActive'] != false,
                    editLocation: '/admin/students/${widget.studentId}/edit',
                    service: service,
                    onChanged: _load,
                  ),
                ],
              ),
            ),
    );
  }
}
