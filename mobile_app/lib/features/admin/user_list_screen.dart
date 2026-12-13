import 'dart:async';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../core/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/list_group.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/error_state.dart';
import '../../core/widgets/skeleton_box.dart';
import '../../core/widgets/status_text.dart';
import '../../services/admin_service.dart';
import 'admin_widgets.dart';
import 'student_form_screen.dart' show studentStatusLabels;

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
  List<dynamic> programs = [];
  String? programId;
  bool _scopeRead = false;
  // Nomor permintaan terakhir: hasil pencarian lama yang datang belakangan diabaikan.
  int _requestId = 0;

  @override
  void initState() { super.initState(); _load(); }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Chip prodi hanya untuk admin jurusan di daftar mahasiswa.
    if (_scopeRead || !isStudent) return;
    _scopeRead = true;
    if (AdminScopeInfo.of(context).isDepartment) {
      service.getStudyPrograms().then((value) { if (mounted) setState(() => programs = value); }, onError: (_) {});
    }
  }

  @override
  void dispose() { debounce?.cancel(); super.dispose(); }

  Future<void> _load() async {
    final requestId = ++_requestId;
    setState(() { loading = true; error = null; });
    try {
      final result = isStudent ? await service.getStudents(q: query, studyProgramId: programId) : await service.getLecturers(q: query);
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
    // Rombel sudah memuat kode prodi ("TRPL 3A"); tanpa rombel tampil kode prodi saja.
    final group = user['classGroup'] is Map ? user['classGroup']['name'] : null;
    final program = user['studyProgram'] is Map ? user['studyProgram']['code'] : null;
    final status = user['status'];
    return [
      user['nim'],
      group ?? program ?? 'Belum ada prodi',
      if (user['semester'] != null) 'Smt ${user['semester']}',
      if (status != null && status != 'aktif') studentStatusLabels[status] ?? status,
    ].join(' · ');
  }

  Widget _list() {
    if (loading) return const Column(children: [SkeletonCard(), SizedBox(height: AppSpacing.s12), SkeletonCard()]);
    if (error != null) return ErrorState(message: error!, onRetry: _load);
    if (users.isEmpty) {
      return EmptyState(
        icon: Icons.person_search_rounded,
        title: query.isEmpty ? 'Belum ada akun.' : 'Tidak ditemukan.',
        description: query.isEmpty ? 'Tekan Tambah untuk membuat akun.' : 'Coba kata kunci lain.',
      );
    }
    // Akun nonaktif tetap bisa dibuka: tidak diredupkan, cukup ditandai status "Nonaktif".
    return ListGroup(
      children: [
        for (final item in users)
          Builder(
            builder: (_) {
              final user = Map<String, dynamic>.from(item);
              final active = user['isActive'] != false;
              return ListRow(
                onTap: () => _open('$basePath/${user['id']}'),
                title: Text(user['name']?.toString() ?? '-'),
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(_subtitle(user), style: AppText.caption.copyWith(fontFeatures: const [FontFeature.tabularFigures()])),
                    if (!active) ...[const SizedBox(height: AppSpacing.s4), const StatusText(text: 'Nonaktif', icon: Icons.block_rounded, color: AppColors.danger)],
                  ],
                ),
              );
            },
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(isStudent ? 'Mahasiswa' : 'Dosen'),
      actions: [
        if (isStudent) IconButton(tooltip: 'Import CSV', icon: const Icon(Icons.upload_file_rounded), onPressed: () => _open('/admin/students/import')),
      ],
    ),
    // Dosen hanya bisa ditambah admin jurusan.
    floatingActionButton: isStudent || AdminScopeInfo.of(context).isDepartment
        ? FloatingActionButton.extended(onPressed: () => _open('$basePath/new'), icon: const Icon(Icons.add_rounded), label: const Text('Tambah'))
        : null,
    body: RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(AppSpacing.gutter, AppSpacing.s8, AppSpacing.gutter, 96),
        children: [
          TextField(
            onChanged: _onSearch,
            style: AppText.body,
            decoration: InputDecoration(hintText: isStudent ? 'Cari nama atau NIM' : 'Cari nama atau NIP', prefixIcon: const Icon(Icons.search_rounded, size: 20)),
          ),
          if (programs.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.s12),
            ProgramFilterChips(programs: programs, selectedId: programId, onChanged: (value) { setState(() => programId = value); _load(); }),
          ],
          const SizedBox(height: AppSpacing.s16),
          _list(),
        ],
      ),
    ),
  );
}
