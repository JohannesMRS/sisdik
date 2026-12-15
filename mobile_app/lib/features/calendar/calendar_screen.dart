import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import '../../core/api_client.dart';
import '../../core/formatters.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/error_state.dart';
import '../../core/widgets/list_group.dart';
import '../../core/widgets/section_header.dart';
import '../../core/widgets/skeleton_box.dart';
import '../../services/calendar_service.dart';
import '../home/home_info_section.dart';

/// Kelompokkan agenda per bulan tanggal mulai, urutan dipertahankan.
Map<String, List<Map<String, dynamic>>> groupEventsByMonth(List<dynamic> events) {
  final groups = <String, List<Map<String, dynamic>>>{};
  for (final raw in events) {
    final item = Map<String, dynamic>.from(raw as Map);
    groups.putIfAbsent(formatMonthYear(item['startsOn']), () => []).add(item);
  }
  return groups;
}

/// Baris agenda: ikon jenis, judul, "UTS · 12–16 Okt", keterangan opsional.
Widget eventRow(Map<String, dynamic> item, {VoidCallback? onTap, Widget? trailing}) => ListRow(
  onTap: onTap,
  crossAxisAlignment: CrossAxisAlignment.start,
  leading: Icon(eventKindIcon(item['kind']?.toString()), color: AppColors.inkMuted),
  title: Text(item['title']?.toString() ?? '-'),
  subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    Text('${eventKindLabels[item['kind']] ?? 'Agenda'} · ${formatDateRange(item['startsOn'], item['endsOn'])}', style: AppText.caption),
    if ((item['description'] ?? '').toString().isNotEmpty) Text(item['description'].toString(), style: AppText.caption),
  ]),
  trailing: trailing,
);

/// Kalender akademik periode aktif untuk semua peran.
class CalendarScreen extends StatefulWidget {
  final CalendarService? service;
  const CalendarScreen({super.key, this.service});
  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> {
  late final service = widget.service ?? CalendarService();
  bool loading = true;
  String? error;
  List<dynamic> events = [];

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    setState(() { loading = true; error = null; });
    try { events = await service.list(); }
    on DioException catch (e) { error = ApiClient.mapError(e); }
    finally { if (mounted) setState(() => loading = false); }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Kalender Akademik')),
    body: loading
        ? ListView(padding: const EdgeInsets.all(AppSpacing.gutter), children: const [SkeletonCard()])
        : error != null
        ? ErrorState(message: error!, onRetry: _load)
        : events.isEmpty
        ? const EmptyState(icon: Icons.event_outlined, title: 'Belum ada agenda.', description: 'Admin jurusan mengisi kalender akademik.')
        : RefreshIndicator(
            onRefresh: _load,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(AppSpacing.gutter, AppSpacing.s8, AppSpacing.gutter, AppSpacing.s32),
              children: [
                for (final entry in groupEventsByMonth(events).entries) ...[
                  SectionHeader(title: entry.key),
                  ListGroup(children: [for (final item in entry.value) eventRow(item)]),
                  const SizedBox(height: AppSpacing.section),
                ],
              ],
            ),
          ),
  );
}
