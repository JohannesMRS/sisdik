import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../core/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/list_group.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/error_state.dart';
import '../../core/widgets/section_header.dart';
import '../../core/widgets/skeleton_box.dart';
import '../../core/widgets/status_text.dart';
import '../../services/lecturer_service.dart';
import '../../core/formatters.dart';

/// "Kelas Saya": kelas yang diampu dosen (MK × rombel × periode) dan rombel perwaliannya.
class LecturerCoursesScreen extends StatefulWidget {
  // Dapat diganti saat pengujian.
  final LecturerService? service;
  const LecturerCoursesScreen({super.key, this.service});
  @override
  State<LecturerCoursesScreen> createState() => _LecturerCoursesScreenState();
}

class _LecturerCoursesScreenState extends State<LecturerCoursesScreen> {
  late final service = widget.service ?? LecturerService();
  bool loading = true;
  String? error;
  List<dynamic> classes = [];
  List<dynamic> advisees = [];

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    setState(() { loading = true; error = null; });
    try {
      final results = await Future.wait([service.getClasses(), service.getAdvisees()]);
      classes = results[0];
      advisees = results[1];
    }
    on DioException catch (e) { error = ApiClient.mapError(e); }
    finally { if (mounted) setState(() => loading = false); }
  }

  Widget _classRow(Map<String, dynamic> item) {
    final course = Map<String, dynamic>.from(item['course'] as Map? ?? {});
    final period = Map<String, dynamic>.from(item['period'] as Map? ?? {});
    final schedules = List<dynamic>.from(item['schedules'] as List? ?? []);
    return ListRow(
      crossAxisAlignment: CrossAxisAlignment.start,
      onTap: () async {
        await context.push('/lecturer/classes/${item['id']}');
        if (mounted) await _load();
      },
      title: Text('${course['code'] ?? ''} · ${course['name'] ?? ''}'),
      subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(item['classGroupName']?.toString() ?? '', style: AppText.bodyMedium),
        Text('${course['credits']} SKS · ${item['memberCount'] ?? 0} mahasiswa${period['isActive'] == true ? '' : ' · ${period['label'] ?? ''}'}', style: AppText.dataCaption),
        for (final scheduleItem in schedules) Text(formatSchedule(Map<String, dynamic>.from(scheduleItem))),
        if (item['isCoordinator'] == true) ...[
          const SizedBox(height: AppSpacing.s4),
          const StatusText(text: 'Koordinator', icon: Icons.star_rounded, color: AppColors.navy),
        ],
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final active = classes.where((c) => (c['period'] as Map?)?['isActive'] == true).toList();
    final history = classes.where((c) => (c['period'] as Map?)?['isActive'] != true).toList();
    return Scaffold(
      appBar: AppBar(title: const Text('Kelas Saya'), actions: [
        IconButton(tooltip: 'Jadwal Mingguan', icon: const Icon(Icons.calendar_view_week_rounded), onPressed: () => context.push('/lecturer/schedule')),
      ]),
      body: loading
        ? ListView(padding: const EdgeInsets.all(AppSpacing.gutter), children: const [SkeletonCard(), SizedBox(height: AppSpacing.s12), SkeletonCard()])
        : error != null
          ? ErrorState(message: error!, onRetry: _load)
          : classes.isEmpty && advisees.isEmpty
            ? const EmptyState(icon: Icons.menu_book_rounded, title: 'Belum ada kelas yang diampu.', description: 'Admin prodi menugaskan dosen ke kelas setiap semester.')
            : RefreshIndicator(
                onRefresh: _load,
                child: ListView(padding: const EdgeInsets.fromLTRB(AppSpacing.gutter, AppSpacing.s8, AppSpacing.gutter, AppSpacing.s32), children: [
                  if (active.isEmpty)
                    Text('Belum ada kelas pada periode aktif.', style: AppText.body.copyWith(color: AppColors.inkMuted))
                  else
                    ListGroup(children: [for (final item in active) _classRow(Map<String, dynamic>.from(item))]),
                  if (advisees.isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.section),
                    const SectionHeader(title: 'Rombel perwalian'),
                    ListGroup(children: [
                      for (final item in advisees)
                        Builder(builder: (_) {
                          final group = Map<String, dynamic>.from(item['classGroup'] as Map? ?? {});
                          final students = List<dynamic>.from(item['students'] as List? ?? []);
                          return ListRow(
                            onTap: () => context.push('/lecturer/advisees', extra: item),
                            leading: const Icon(Icons.groups_2_outlined, color: AppColors.inkMuted),
                            title: Text(group['name']?.toString() ?? ''),
                            subtitle: Text('${students.length} mahasiswa', style: AppText.dataCaption),
                          );
                        }),
                    ]),
                  ],
                  if (history.isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.section),
                    const SectionHeader(title: 'Riwayat'),
                    ListGroup(children: [for (final item in history) _classRow(Map<String, dynamic>.from(item))]),
                  ],
                ]),
              ),
    );
  }
}
