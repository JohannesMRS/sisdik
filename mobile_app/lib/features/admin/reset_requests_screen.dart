import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../core/api_client.dart';
import '../../core/formatters.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/list_group.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/error_state.dart';
import '../../core/widgets/skeleton_box.dart';
import '../../services/admin_service.dart';

/// Permintaan Lupa Password yang menunggu; ketuk untuk membuka detail akun lalu Reset password.
class ResetRequestsScreen extends StatefulWidget {
  final AdminService? service;
  const ResetRequestsScreen({super.key, this.service});
  @override
  State<ResetRequestsScreen> createState() => _ResetRequestsScreenState();
}

class _ResetRequestsScreenState extends State<ResetRequestsScreen> {
  late final service = widget.service ?? AdminService();
  bool loading = true;
  String? error;
  List<dynamic> requests = [];

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    setState(() { loading = true; error = null; });
    try { requests = await service.getResetRequests(); }
    on DioException catch (e) { error = ApiClient.mapError(e); }
    finally { if (mounted) setState(() => loading = false); }
  }

  Future<void> _open(Map<String, dynamic> request) async {
    final base = request['role'] == 'lecturer' ? '/admin/lecturers' : '/admin/students';
    await context.push('$base/${request['userId']}');
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Permintaan Reset Password')),
    body: loading
        ? ListView(
            padding: const EdgeInsets.all(AppSpacing.gutter),
            children: const [
              SkeletonCard(),
              SizedBox(height: AppSpacing.s12),
              SkeletonCard(),
            ],
          )
        : error != null
        ? ErrorState(message: error!, onRetry: _load)
        : requests.isEmpty
        ? const EmptyState(icon: Icons.lock_open_rounded, title: 'Tidak ada permintaan reset password.', description: 'Permintaan dari layar Lupa Password akan muncul di sini.')
        : RefreshIndicator(
            onRefresh: _load,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(AppSpacing.gutter, AppSpacing.s8, AppSpacing.gutter, AppSpacing.s32),
              children: [
                ListGroup(
                  children: [
                    for (final item in requests)
                      Builder(
                        builder: (_) {
                          final request = Map<String, dynamic>.from(item);
                          final role = request['role'] == 'lecturer' ? 'Dosen' : 'Mahasiswa';
                          return ListRow(
                            onTap: () => _open(request),
                            title: Text(request['name']?.toString() ?? '-'),
                            subtitle: Text(
                              '${request['identifier']} · $role · ${formatDateTime(parseDeadline(request['requestedAt']))}',
                              style: AppText.caption.copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
                            ),
                          );
                        },
                      ),
                  ],
                ),
              ],
            ),
          ),
  );
}
