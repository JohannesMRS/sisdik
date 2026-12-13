import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../core/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/error_state.dart';
import '../../core/widgets/list_group.dart';
import '../../core/widgets/section_header.dart';
import '../../core/widgets/skeleton_box.dart';
import '../../services/admin_service.dart';

/// Daftar rombel dikelompokkan per angkatan: nama (mis. TRPL 3A), jumlah mahasiswa, dan dosen wali.
class ClassGroupListScreen extends StatefulWidget {
  final AdminService? service;
  const ClassGroupListScreen({super.key, this.service});
  @override
  State<ClassGroupListScreen> createState() => _ClassGroupListScreenState();
}

class _ClassGroupListScreenState extends State<ClassGroupListScreen> {
  late final service = widget.service ?? AdminService();
  bool loading = true;
  String? error;
  List<dynamic> groups = [];

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    setState(() { loading = true; error = null; });
    try { groups = await service.getClassGroups(); }
    on DioException catch (e) { error = ApiClient.mapError(e); }
    finally { if (mounted) setState(() => loading = false); }
  }

  Future<void> _open(String location) async {
    await context.push(location);
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final byCohort = <String, List<Map<String, dynamic>>>{};
    for (final item in groups) {
      final group = Map<String, dynamic>.from(item);
      byCohort.putIfAbsent('${group['studyProgram']?['code'] ?? ''} · Angkatan ${group['cohortYear']}', () => []).add(group);
    }
    return Scaffold(
      appBar: AppBar(title: const Text('Rombel')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _open('/admin/class-groups/new'),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Tambah'),
      ),
      body: loading
          ? ListView(padding: const EdgeInsets.all(AppSpacing.gutter), children: const [SkeletonCard()])
          : error != null
          ? ErrorState(message: error!, onRetry: _load)
          : groups.isEmpty
          ? const EmptyState(icon: Icons.groups_rounded, title: 'Belum ada rombel.', description: 'Tambah rombel atau import mahasiswa dari CSV.')
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(AppSpacing.gutter, AppSpacing.s8, AppSpacing.gutter, 96),
                children: [
                  for (final entry in byCohort.entries) ...[
                    SectionHeader(title: entry.key),
                    ListGroup(
                      children: [
                        for (final group in entry.value)
                          ListRow(
                            onTap: () => _open('/admin/class-groups/${group['id']}'),
                            title: Text(group['name']?.toString() ?? '-'),
                            subtitle: Text(
                              '${group['studentCount'] ?? 0} mahasiswa · Wali: ${group['advisor'] is Map ? group['advisor']['name'] : '-'}',
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.s16),
                  ],
                ],
              ),
            ),
    );
  }
}
