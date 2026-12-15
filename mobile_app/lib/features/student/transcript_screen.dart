import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import '../../core/api_client.dart';
import '../../core/formatters.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/error_state.dart';
import '../../core/widgets/key_value.dart';
import '../../core/widgets/list_group.dart';
import '../../core/widgets/section_header.dart';
import '../../core/widgets/skeleton_box.dart';
import '../../services/student_service.dart';

/// Transkrip mahasiswa: IPK, total SKS, dan nilai per semester (hanya yang disahkan Kaprodi).
class TranscriptScreen extends StatefulWidget {
  final StudentService? service;
  const TranscriptScreen({super.key, this.service});
  @override
  State<TranscriptScreen> createState() => _TranscriptScreenState();
}

class _TranscriptScreenState extends State<TranscriptScreen> {
  late final service = widget.service ?? StudentService();
  Map<String, dynamic>? data;
  bool loading = true;
  String? error;

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    setState(() { loading = true; error = null; });
    try { data = await service.getTranscript(); }
    on DioException catch (e) { error = ApiClient.mapError(e); }
    finally { if (mounted) setState(() => loading = false); }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Transkrip')),
    body: loading
      ? const Padding(padding: EdgeInsets.all(AppSpacing.gutter), child: SkeletonCard())
      : error != null
        ? ErrorState(message: error!, onRetry: _load)
        : RefreshIndicator(onRefresh: _load, child: _body()),
  );

  Widget _body() {
    final semesters = List<Map<String, dynamic>>.from((data?['semesters'] as List? ?? []).map((e) => Map<String, dynamic>.from(e as Map)));
    return ListView(padding: const EdgeInsets.fromLTRB(AppSpacing.gutter, AppSpacing.s8, AppSpacing.gutter, AppSpacing.s32), children: [
      KeyValueRow(children: [
        KeyValue(label: 'IPK', value: formatGpa(data?['gpa']), isData: true, large: true),
        KeyValue(label: 'Total SKS', value: '${data?['totalCredits'] ?? 0}', isData: true, large: true),
      ]),
      const SizedBox(height: AppSpacing.section),
      if (semesters.isEmpty)
        const EmptyState(icon: Icons.school_outlined, title: 'Belum ada nilai yang disahkan.', description: 'Nilai muncul setelah disahkan Kaprodi.')
      else
        for (final semester in semesters) ...[
          SectionHeader(title: (semester['period'] as Map?)?['label']?.toString() ?? ''),
          Text('IPS ${formatGpa(semester['ips'])} · ${semester['credits']} SKS', style: AppText.body.copyWith(color: AppColors.inkMuted)),
          const SizedBox(height: AppSpacing.s8),
          ListGroup(children: [
            for (final item in semester['courses'] as List? ?? [])
              Builder(builder: (_) {
                final course = Map<String, dynamic>.from(item as Map);
                final repeated = course['repeated'] == true;
                return ListRow(
                  title: Text(course['name']?.toString() ?? ''),
                  subtitle: Row(children: [
                    Text('${course['code']} · ${course['credits']} SKS', style: AppText.dataCaption),
                    if (repeated) ...[
                      const SizedBox(width: AppSpacing.s8),
                      Text('diulang', style: AppText.caption.copyWith(color: AppColors.amber)),
                    ],
                  ]),
                  trailing: Column(crossAxisAlignment: CrossAxisAlignment.end, mainAxisSize: MainAxisSize.min, children: [
                    Text(course['letter']?.toString() ?? '-', style: AppText.heading.copyWith(color: repeated ? AppColors.inkMuted : AppColors.ink)),
                    if (course['score'] != null) Text(formatScore(course['score']), style: AppText.dataCaption),
                  ]),
                );
              }),
          ]),
          const SizedBox(height: AppSpacing.section),
        ],
    ]);
  }
}
