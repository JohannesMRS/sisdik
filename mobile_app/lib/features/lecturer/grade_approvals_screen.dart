import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../core/api_client.dart';
import '../../core/formatters.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/error_state.dart';
import '../../core/widgets/list_group.dart';
import '../../core/widgets/section_header.dart';
import '../../core/widgets/skeleton_box.dart';
import '../../services/grade_service.dart';

/// Antrean Kaprodi: nilai kelas & impor yang menunggu pengesahan, serta revisi nilai.
class GradeApprovalsScreen extends StatefulWidget {
  final GradeService? service;
  // Navigasi ke rincian batch; bisa diganti saat pengujian (tanpa GoRouter).
  final Future<void> Function(String batchId)? openBatch;
  const GradeApprovalsScreen({super.key, this.service, this.openBatch});
  @override
  State<GradeApprovalsScreen> createState() => _GradeApprovalsScreenState();
}

class _GradeApprovalsScreenState extends State<GradeApprovalsScreen> {
  late final service = widget.service ?? GradeService();
  Map<String, dynamic>? data;
  bool loading = true;
  String? error;

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    setState(() { loading = true; error = null; });
    try { data = await service.listApprovals(); }
    on DioException catch (e) { error = ApiClient.mapError(e); }
    finally { if (mounted) setState(() => loading = false); }
  }

  Future<void> _open(String batchId) async {
    final open = widget.openBatch ?? (id) => context.push('/lecturer/grade-approvals/batches/$id');
    await open(batchId);
    if (mounted) await _load();
  }

  Future<void> _decide(Map<String, dynamic> revision, bool approve) async {
    try {
      await service.decideRevision(revision['id'].toString(), approve);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(approve ? 'Revisi disetujui.' : 'Revisi ditolak.')));
      }
      await _load();
    } on DioException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(ApiClient.mapError(e))));
    }
  }

  String _batchTitle(Map<String, dynamic> batch) {
    final klass = batch['class'] as Map?;
    if (klass != null) return '${klass['courseCode']} · ${klass['courseName']}';
    return 'Impor nilai lama · ${(batch['studyProgram'] as Map?)?['code'] ?? ''}';
  }

  String _batchSubtitle(Map<String, dynamic> batch) {
    final klass = batch['class'] as Map?;
    final parts = [
      ?klass?['classGroupName']?.toString(),
      ?(batch['period'] as Map?)?['label']?.toString(),
      '${batch['studentCount']} nilai',
      if (batch['submittedBy'] != null) 'oleh ${batch['submittedBy']}',
    ];
    return parts.join(' · ');
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Pengesahan Nilai')),
    body: loading
      ? const Padding(padding: EdgeInsets.all(AppSpacing.gutter), child: SkeletonCard())
      : error != null
        ? ErrorState(message: error!, onRetry: _load)
        : RefreshIndicator(onRefresh: _load, child: _body()),
  );

  Widget _body() {
    final batches = List<Map<String, dynamic>>.from((data?['batches'] as List? ?? []).map((e) => Map<String, dynamic>.from(e as Map)));
    final revisions = List<Map<String, dynamic>>.from((data?['revisions'] as List? ?? []).map((e) => Map<String, dynamic>.from(e as Map)));
    if (batches.isEmpty && revisions.isEmpty) {
      return ListView(children: const [
        EmptyState(icon: Icons.task_alt_rounded, title: 'Tidak ada antrean.', description: 'Semua nilai sudah diproses.'),
      ]);
    }
    return ListView(padding: const EdgeInsets.fromLTRB(AppSpacing.gutter, AppSpacing.s8, AppSpacing.gutter, AppSpacing.s32), children: [
      SectionHeader(title: 'Menunggu pengesahan (${batches.length})'),
      if (batches.isEmpty)
        Text('Tidak ada nilai yang menunggu.', style: AppText.body.copyWith(color: AppColors.inkMuted))
      else
        ListGroup(children: [
          for (final batch in batches)
            ListRow(
              onTap: () => _open(batch['id'].toString()),
              title: Text(_batchTitle(batch)),
              subtitle: Text(_batchSubtitle(batch), style: AppText.caption.copyWith(color: AppColors.inkMuted)),
            ),
        ]),
      const SizedBox(height: AppSpacing.section),
      SectionHeader(title: 'Revisi nilai (${revisions.length})'),
      if (revisions.isEmpty)
        Text('Tidak ada revisi yang menunggu.', style: AppText.body.copyWith(color: AppColors.inkMuted))
      else
        ListGroup(children: [
          for (final revision in revisions)
            ListRow(
              title: Text('${(revision['student'] as Map?)?['name']} · ${(revision['course'] as Map?)?['code']}'),
              subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${formatScore(revision['oldScore'])} ${revision['oldLetter']} → ${formatScore(revision['newScore'])} ${revision['newLetter']}',
                  style: AppText.bodyMedium),
                Text('${revision['reason']}${revision['requestedBy'] == null ? '' : ' — ${revision['requestedBy']}'}',
                  style: AppText.caption.copyWith(color: AppColors.inkMuted)),
                Row(children: [
                  TextButton(onPressed: () => _decide(revision, true), child: const Text('Setujui')),
                  TextButton(onPressed: () => _decide(revision, false), child: const Text('Tolak')),
                ]),
              ]),
            ),
        ]),
    ]);
  }
}
