import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import '../../core/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/list_group.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/error_state.dart';
import '../../core/widgets/section_header.dart';
import '../../core/widgets/skeleton_box.dart';
import '../../services/admin_service.dart';
import 'account_actions.dart';
import 'admin_widgets.dart';

/// Detail dosen: data akun, MK yang diampu, dan aksi akun.
class LecturerDetailScreen extends StatefulWidget {
  final String lecturerId;
  final AdminService? service;
  const LecturerDetailScreen({super.key, required this.lecturerId, this.service});
  @override
  State<LecturerDetailScreen> createState() => _LecturerDetailScreenState();
}

class _LecturerDetailScreenState extends State<LecturerDetailScreen> {
  late final service = widget.service ?? AdminService();
  bool loading = true;
  String? error;
  Map<String, dynamic>? lecturer;

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    setState(() { loading = true; error = null; });
    try { lecturer = await service.getLecturer(widget.lecturerId); }
    on DioException catch (e) { error = ApiClient.mapError(e); }
    finally { if (mounted) setState(() => loading = false); }
  }

  @override
  Widget build(BuildContext context) {
    final data = lecturer;
    final courses = List<dynamic>.from(data?['courses'] ?? const []);
    return Scaffold(
      appBar: AppBar(title: const Text('Detail Dosen')),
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
                  // Kepala tipografis: nama sebagai judul, identitas dan status di bawahnya.
                  Text(data['name']?.toString() ?? '-', style: AppText.title),
                  const SizedBox(height: AppSpacing.s4),
                  Text('NIP ${data['nip']} · ${data['isActive'] == false ? 'Nonaktif' : 'Aktif'}', style: AppText.caption.copyWith(fontFeatures: const [FontFeature.tabularFigures()])),
                  const SizedBox(height: AppSpacing.section),
                  const SectionHeader(title: 'Mata kuliah diampu'),
                  if (courses.isEmpty)
                    const EmptyState(icon: Icons.menu_book_rounded, title: 'Belum mengampu mata kuliah.', description: 'Tambahkan dosen dari detail mata kuliah.')
                  else
                    ListGroup(
                      children: [
                        for (final course in courses)
                          ListRow(
                            title: Text(course['name']?.toString() ?? '-'),
                            subtitle: Text('${course['code']} · Semester ${course['semester']}', style: AppText.caption.copyWith(fontFeatures: const [FontFeature.tabularFigures()])),
                          ),
                      ],
                    ),
                  if ((data['positions'] as List? ?? const []).isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.section),
                    const SectionHeader(title: 'Jabatan'),
                    ListGroup(
                      children: [
                        for (final position in data['positions'] as List)
                          ListRow(
                            title: Text(positionLabels[position['position']] ?? position['position'].toString()),
                            subtitle: Text(position['scopeName']?.toString() ?? '-'),
                          ),
                      ],
                    ),
                  ],
                  // Akun dosen milik jurusan: hanya admin jurusan yang bisa mengubah/menonaktifkan.
                  if (AdminScopeInfo.of(context).isDepartment) ...[
                    const SizedBox(height: AppSpacing.section),
                    AccountActions(
                      userId: widget.lecturerId,
                      name: data['name']?.toString() ?? '',
                      identifierLabel: 'NIP',
                      isActive: data['isActive'] != false,
                      editLocation: '/admin/lecturers/${widget.lecturerId}/edit',
                      service: service,
                      onChanged: _load,
                    ),
                  ],
                ],
              ),
            ),
    );
  }
}
