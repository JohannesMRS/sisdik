import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../../core/api_client.dart';
import '../../core/formatters.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/error_state.dart';
import '../../core/widgets/info_tile.dart';
import '../../core/widgets/profile_avatar.dart';
import '../../core/widgets/section_header.dart';
import '../../core/widgets/skeleton_box.dart';
import '../../providers/auth_provider.dart';
import '../../services/admin_service.dart';
import '../../services/student_service.dart';
import 'admin_widgets.dart';

/// Dashboard admin: sapaan, ringkasan jumlah data, dan aksi cepat.
class AdminHomeScreen extends StatefulWidget {
  // Dapat diganti saat pengujian.
  final AdminService? service;
  final StudentService? profileService;
  const AdminHomeScreen({super.key, this.service, this.profileService});
  @override
  State<AdminHomeScreen> createState() => _AdminHomeScreenState();
}

class _AdminHomeScreenState extends State<AdminHomeScreen> {
  late final service = widget.service ?? AdminService();
  // GET /me berlaku untuk semua peran; layanannya berada di StudentService.
  late final profileService = widget.profileService ?? StudentService();
  bool loading = true;
  String? error;
  Map<String, dynamic> summary = const {};

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    setState(() { loading = true; error = null; });
    try {
      final profileUpdate = _refreshProfile();
      summary = await service.getSummary();
      await profileUpdate;
    } on DioException catch (e) {
      error = ApiClient.mapError(e);
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> _refreshProfile() async {
    try {
      final profile = await profileService.getProfile();
      if (mounted) context.read<AuthProvider>().applyProfile(profile);
    } catch (_) {
      // Gagal memuat profil tidak menghalangi Dashboard.
    }
  }

  Future<void> _open(String location) async {
    await context.push(location);
    if (mounted) await _load();
  }

  Widget _content() {
    if (loading) return const Column(children: [SkeletonCard(), SizedBox(height: AppSpacing.md), SkeletonCard()]);
    if (error != null) return ErrorState(message: error!, onRetry: _load);
    final pending = summary['pendingResetRequests'] ?? 0;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      AppCard(child: Column(children: [
        Row(children: [
          Expanded(child: InfoTile(label: 'Mahasiswa', value: '${summary['students'] ?? 0}', icon: Icons.school_rounded)),
          const SizedBox(width: AppSpacing.md),
          Expanded(child: InfoTile(label: 'Dosen', value: '${summary['lecturers'] ?? 0}', icon: Icons.person_rounded)),
        ]),
        const SizedBox(height: AppSpacing.lg),
        Row(children: [
          Expanded(child: InfoTile(label: 'Prodi', value: '${summary['studyPrograms'] ?? 0}', icon: Icons.account_balance_rounded)),
          const SizedBox(width: AppSpacing.md),
          Expanded(child: InfoTile(label: 'Mata kuliah', value: '${summary['courses'] ?? 0}', icon: Icons.menu_book_rounded)),
        ]),
      ])),
      const SizedBox(height: AppSpacing.xl),
      const SectionHeader(title: 'Aksi cepat'),
      AdminMenuCard(icon: Icons.person_add_alt_1_rounded, title: 'Tambah mahasiswa', onTap: () => _open('/admin/students/new')),
      AdminMenuCard(icon: Icons.person_add_rounded, title: 'Tambah dosen', onTap: () => _open('/admin/lecturers/new')),
      AdminMenuCard(
        icon: Icons.lock_reset_rounded,
        title: 'Permintaan reset password',
        subtitle: pending == 0 ? 'Tidak ada yang menunggu' : '$pending menunggu',
        onTap: () => _open('/admin/reset-requests'),
      ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final user = auth.user ?? const {};
    return Scaffold(
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _load,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.xl, AppSpacing.lg, AppSpacing.xxl),
            children: [
              Row(children: [
                ProfileAvatar(name: user['name']?.toString(), photo: auth.photoBytes, size: 48),
                const SizedBox(width: AppSpacing.md),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${greeting(DateTime.now())},', style: AppText.support),
                  Text(user['name']?.toString() ?? '-', style: AppText.pageHeading, maxLines: 1, overflow: TextOverflow.ellipsis),
                ])),
              ]),
              const SizedBox(height: AppSpacing.xl),
              _content(),
            ],
          ),
        ),
      ),
    );
  }
}
