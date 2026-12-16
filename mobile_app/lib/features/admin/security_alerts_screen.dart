import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import '../../core/widgets/tonal_icon.dart';
import '../../core/api_client.dart';
import '../../core/formatters.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/error_state.dart';
import '../../core/widgets/list_group.dart';
import '../../services/admin_service.dart';

const _ranges = [1, 7, 30];

/// Fase 4B: peringatan keamanan dalam cakupan admin (login gagal berulang, akun nonaktif, presensi terkunci).
class SecurityAlertsScreen extends StatefulWidget {
  final AdminService? service;
  const SecurityAlertsScreen({super.key, this.service});

  @override
  State<SecurityAlertsScreen> createState() => _SecurityAlertsScreenState();
}

class _SecurityAlertsScreenState extends State<SecurityAlertsScreen> {
  late final service = widget.service ?? AdminService();
  int days = 7;
  List<dynamic> items = [];
  bool loading = true;
  String? error;

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    setState(() { loading = true; error = null; });
    try {
      items = List<dynamic>.from((await service.securityAlerts(days: days))['items'] as List? ?? []);
    } on DioException catch (e) {
      error = ApiClient.mapError(e);
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Widget _row(Map item) {
    final user = item['user'] is Map ? Map.from(item['user'] as Map) : null;
    final who = user == null
      ? 'IP ${item['ipAddress']}'
      : [user['fullName'], user['identifier'], if (user['studyProgram'] is Map) user['studyProgram']['code']].join(' · ');
    final first = formatDateTime(parseDeadline(item['firstAt']));
    final last = formatDateTime(parseDeadline(item['lastAt']));
    return ListRow(
      leading: Icon(user == null ? Icons.public_rounded : Icons.gpp_maybe_outlined),
      leadingTone: Tone.gold,
      title: Text(item['label']?.toString() ?? '', style: AppText.bodyMedium),
      subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(who),
        Text('${item['count']} kali · ${first == last ? last : '$first – $last'}', style: AppText.dataCaption),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Peringatan keamanan')),
    body: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(AppSpacing.gutter, AppSpacing.s8, AppSpacing.gutter, AppSpacing.s8),
        child: Wrap(spacing: AppSpacing.s8, children: [
          for (final range in _ranges)
            ChoiceChip(
              label: Text('$range hari'),
              selected: days == range,
              onSelected: (_) { if (days != range) { days = range; _load(); } },
            ),
        ]),
      ),
      Expanded(
        child: loading
          ? const Center(child: Text('Memuat…'))
          : error != null
            ? ErrorState(message: error!, onRetry: _load)
            : items.isEmpty
              ? const EmptyState(icon: Icons.verified_user_outlined, title: 'Tidak ada peringatan.', description: 'Tidak ada kejadian mencurigakan pada rentang ini.')
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(padding: const EdgeInsets.fromLTRB(AppSpacing.gutter, 0, AppSpacing.gutter, AppSpacing.s32), children: [
                    ListGroup(children: [for (final item in items) _row(Map.from(item as Map))]),
                  ]),
                ),
      ),
    ]),
  );
}
