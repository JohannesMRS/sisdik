import 'dart:async';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../core/api_client.dart';
import '../../core/formatters.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/error_state.dart';
import '../../core/widgets/skeleton_box.dart';
import '../../core/widgets/status_text.dart';
import '../../services/admin_service.dart';

/// Daftar akun mahasiswa (`role: 'student'`) atau dosen (`role: 'lecturer'`) dengan pencarian.
class UserListScreen extends StatefulWidget {
  final String role;
  final AdminService? service;
  const UserListScreen({super.key, required this.role, this.service});
  @override
  State<UserListScreen> createState() => _UserListScreenState();
}

class _UserListScreenState extends State<UserListScreen> {
  late final service = widget.service ?? AdminService();
  bool get isStudent => widget.role == 'student';
  String get basePath => isStudent ? '/admin/students' : '/admin/lecturers';
  bool loading = true;
  String? error;
  String query = '';
  Timer? debounce;
  List<dynamic> users = [];
  // Nomor permintaan terakhir: hasil pencarian lama yang datang belakangan diabaikan.
  int _requestId = 0;

  @override
  void initState() { super.initState(); _load(); }

  @override
  void dispose() { debounce?.cancel(); super.dispose(); }

  Future<void> _load() async {
    final requestId = ++_requestId;
    setState(() { loading = true; error = null; });
    try {
      final result = isStudent ? await service.getStudents(q: query) : await service.getLecturers(q: query);
      if (requestId == _requestId) users = result;
    } on DioException catch (e) {
      if (requestId == _requestId) error = ApiClient.mapError(e);
    } finally {
      if (mounted && requestId == _requestId) setState(() => loading = false);
    }
  }

  void _onSearch(String value) {
    // Tunggu 300 ms setelah berhenti mengetik agar tidak memanggil API tiap huruf.
    debounce?.cancel();
    debounce = Timer(const Duration(milliseconds: 300), () {
      query = value.trim();
      _load();
    });
  }

  Future<void> _open(String location) async {
    await context.push(location);
    if (mounted) await _load();
  }

  String _subtitle(Map<String, dynamic> user) {
    if (!isStudent) return '${user['nip']} · ${user['courseCount'] ?? 0} MK';
    final program = user['studyProgram'] is Map ? user['studyProgram']['code'] : '-';
    return '${user['nim']} · $program · IPK ${formatGpa(user['gpa'])}';
  }

  Widget _list() {
    if (loading) return const Column(children: [SkeletonCard(), SizedBox(height: AppSpacing.md), SkeletonCard()]);
    if (error != null) return ErrorState(message: error!, onRetry: _load);
    if (users.isEmpty) {
      return EmptyState(
        icon: Icons.person_search_rounded,
        title: query.isEmpty ? 'Belum ada akun.' : 'Tidak ditemukan.',
        description: query.isEmpty ? 'Tekan Tambah untuk membuat akun.' : 'Coba kata kunci lain.',
      );
    }
    return Column(children: [
      for (final item in users)
        Builder(builder: (_) {
          final user = Map<String, dynamic>.from(item);
          final active = user['isActive'] != false;
          return Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
            child: Opacity(
              opacity: active ? 1 : 0.55,
              child: AppCard(
                onTap: () => _open('$basePath/${user['id']}'),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(user['name']?.toString() ?? '-', style: AppText.cardHeading),
                  const SizedBox(height: AppSpacing.xs),
                  Text(_subtitle(user), style: AppText.support),
                  if (!active) ...[
                    const SizedBox(height: AppSpacing.xs),
                    const StatusText(text: 'Nonaktif', icon: Icons.block_rounded, color: AppColors.error),
                  ],
                ]),
              ),
            ),
          );
        }),
    ]);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(isStudent ? 'Mahasiswa' : 'Dosen')),
    floatingActionButton: FloatingActionButton.extended(
      onPressed: () => _open('$basePath/new'),
      icon: const Icon(Icons.add_rounded),
      label: const Text('Tambah'),
    ),
    body: RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.sm, AppSpacing.lg, 96),
        children: [
          TextField(
            onChanged: _onSearch,
            style: AppText.body,
            decoration: InputDecoration(
              hintText: isStudent ? 'Cari nama atau NIM' : 'Cari nama atau NIP',
              prefixIcon: const Icon(Icons.search_rounded, size: 20, color: AppColors.textSecondary),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          _list(),
        ],
      ),
    ),
  );
}
