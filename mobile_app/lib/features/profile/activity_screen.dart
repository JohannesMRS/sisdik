import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import '../../core/api_client.dart';
import '../../core/formatters.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/error_state.dart';
import '../../core/widgets/list_group.dart';
import '../../core/widgets/secondary_button.dart';
import '../../services/profile_service.dart';

IconData _iconFor(String action) {
  if (action.startsWith('LOGIN_FAILED')) return Icons.gpp_maybe_outlined;
  if (action.startsWith('LOGIN') || action == 'LOGOUT') return Icons.login_rounded;
  if (action.startsWith('PASSWORD')) return Icons.lock_reset_rounded;
  if (action.startsWith('FACE') || action.startsWith('BIOMETRIC')) return Icons.face_outlined;
  if (action.startsWith('PROFILE')) return Icons.person_outline_rounded;
  if (action.startsWith('SUBMISSION')) return Icons.upload_file_outlined;
  if (action.startsWith('ATTENDANCE')) return Icons.how_to_reg_outlined;
  if (action.startsWith('GRADE')) return Icons.grading_outlined;
  return Icons.history_rounded;
}

/// Fase 4B: aktivitas akun sendiri (90 hari, terbaru di atas), dimuat per halaman.
class ActivityScreen extends StatefulWidget {
  final ProfileService? service;
  const ActivityScreen({super.key, this.service});

  @override
  State<ActivityScreen> createState() => _ActivityScreenState();
}

class _ActivityScreenState extends State<ActivityScreen> {
  late final service = widget.service ?? ProfileService();
  final items = <dynamic>[];
  String? nextCursor;
  bool loading = true;
  bool loadingMore = false;
  String? error;

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    setState(() { loading = true; error = null; });
    try {
      final page = await service.myActivity();
      items..clear()..addAll(page['items'] as List? ?? []);
      nextCursor = page['nextCursor']?.toString();
    } on DioException catch (e) {
      error = ApiClient.mapError(e);
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> _more() async {
    setState(() => loadingMore = true);
    try {
      final page = await service.myActivity(cursor: nextCursor);
      items.addAll(page['items'] as List? ?? []);
      nextCursor = page['nextCursor']?.toString();
    } on DioException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(ApiClient.mapError(e))));
    } finally {
      if (mounted) setState(() => loadingMore = false);
    }
  }

  Widget _row(Map item) {
    final details = [
      formatDateTime(parseDeadline(item['createdAt'])),
      if (item['summary'] != null) item['summary'].toString(),
      if (item['ipAddress'] != null) 'IP ${item['ipAddress']}',
    ].join(' · ');
    return ListRow(
      leading: Icon(_iconFor(item['action']?.toString() ?? '')),
      title: Text(item['label']?.toString() ?? '', style: AppText.bodyMedium),
      subtitle: Text(details, style: AppText.dataCaption),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Aktivitas akun')),
    body: loading
      ? const Center(child: Text('Memuat…'))
      : error != null
        ? ErrorState(message: error!, onRetry: _load)
        : RefreshIndicator(
            onRefresh: _load,
            child: ListView(padding: const EdgeInsets.fromLTRB(AppSpacing.gutter, AppSpacing.s8, AppSpacing.gutter, AppSpacing.s32), children: [
              Text('Aktivitas 90 hari terakhir, terbaru di atas.', style: AppText.caption.copyWith(color: AppColors.inkMuted)),
              Text('Bukan Anda? Segera ganti password.', style: AppText.caption.copyWith(color: AppColors.inkMuted)),
              const SizedBox(height: AppSpacing.s12),
              if (items.isEmpty)
                const EmptyState(icon: Icons.history_rounded, title: 'Belum ada aktivitas.', description: 'Aktivitas 90 hari terakhir tampil di sini.')
              else
                ListGroup(children: [for (final item in items) _row(Map.from(item as Map))]),
              if (nextCursor != null) ...[
                const SizedBox(height: AppSpacing.s16),
                SecondaryButton(label: loadingMore ? 'Memuat…' : 'Muat lagi', onPressed: loadingMore ? null : _more),
              ],
            ]),
          ),
  );
}
