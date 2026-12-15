import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import '../../core/api_client.dart';
import '../../core/formatters.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/error_state.dart';
import '../../core/widgets/list_group.dart';
import '../../core/widgets/section_header.dart';
import '../../core/widgets/skeleton_box.dart';
import '../../services/schedule_service.dart';

/// Jadwal mingguan dosen (Senin–Sabtu) dari semua kelas yang diampu pada periode aktif.
class WeeklyScheduleScreen extends StatefulWidget {
  final ScheduleService? service;
  const WeeklyScheduleScreen({super.key, this.service});
  @override
  State<WeeklyScheduleScreen> createState() => _WeeklyScheduleScreenState();
}

class _WeeklyScheduleScreenState extends State<WeeklyScheduleScreen> {
  late final service = widget.service ?? ScheduleService();
  bool loading = true;
  String? error;
  List<dynamic> days = [];

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    setState(() { loading = true; error = null; });
    try { days = await service.weekly(); }
    on DioException catch (e) { error = ApiClient.mapError(e); }
    finally { if (mounted) setState(() => loading = false); }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Jadwal Mingguan')),
    body: loading
        ? ListView(padding: const EdgeInsets.all(AppSpacing.gutter), children: const [SkeletonCard()])
        : error != null
        ? ErrorState(message: error!, onRetry: _load)
        : RefreshIndicator(
            onRefresh: _load,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(AppSpacing.gutter, AppSpacing.s8, AppSpacing.gutter, AppSpacing.s32),
              children: [
                for (final raw in days) ...[
                  SectionHeader(title: dayName(raw['dayOfWeek'])),
                  if ((raw['items'] as List? ?? const []).isEmpty)
                    Text('Tidak ada kuliah.', style: AppText.caption)
                  else
                    ListGroup(children: [
                      for (final item in raw['items'] as List)
                        ListRow(
                          title: Text('${item['courseCode']} · ${item['courseName']}'),
                          subtitle: Text('${item['startTime']}–${item['endTime']} · ${item['classLabel']} · ${item['room']}', style: AppText.dataCaption),
                        ),
                    ]),
                  const SizedBox(height: AppSpacing.section),
                ],
              ],
            ),
          ),
  );
}
