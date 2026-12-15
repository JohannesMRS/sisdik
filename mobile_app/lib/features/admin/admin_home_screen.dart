import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../../core/api_client.dart';
import '../../core/formatters.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/status_text.dart';
import '../../core/widgets/list_group.dart';
import '../../core/widgets/key_value.dart';
import '../../core/widgets/error_state.dart';
import '../../core/widgets/profile_avatar.dart';
import '../../core/widgets/section_header.dart';
import '../../core/widgets/skeleton_box.dart';
import '../../providers/auth_provider.dart';
import '../../services/admin_service.dart';
import '../../services/student_service.dart';
import '../../services/home_service.dart';
import '../home/home_info_section.dart';
import 'admin_widgets.dart';

/// Dashboard admin: sapaan, ringkasan jumlah data, dan aksi cepat.
class AdminHomeScreen extends StatefulWidget {
  // Dapat diganti saat pengujian.
  final AdminService? service;
  final StudentService? profileService;
  final HomeService? homeService;
  const AdminHomeScreen({super.key, this.service, this.profileService, this.homeService});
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
  int refreshToken = 0;

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    setState(() { loading = true; error = null; refreshToken++; });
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
    if (loading) return const Column(children: [SkeletonCard(), SizedBox(height: AppSpacing.s12), SkeletonCard()]);
    if (error != null) return ErrorState(message: error!, onRetry: _load);
    final pending = summary['pendingResetRequests'] ?? 0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Ringkasan sebagai angka besar tipografis 2 × 2, tanpa ikon dan kartu.
        KeyValueRow(
          children: [
            KeyValue(label: 'Mahasiswa', value: '${summary['students'] ?? 0}', large: true),
            KeyValue(label: 'Dosen', value: '${summary['lecturers'] ?? 0}', large: true),
          ],
        ),
        const Padding(
          padding: EdgeInsets.symmetric(vertical: AppSpacing.s16),
          child: Divider(),
        ),
        KeyValueRow(
          children: [
            KeyValue(label: 'Prodi', value: '${summary['studyPrograms'] ?? 0}', large: true),
            KeyValue(label: 'Mata kuliah', value: '${summary['courses'] ?? 0}', large: true),
          ],
        ),
        const SizedBox(height: AppSpacing.section),
        const SectionHeader(title: 'Aksi cepat'),
        ListGroup(
          children: [
            AdminMenuCard(icon: Icons.person_add_alt_1_outlined, title: 'Tambah mahasiswa', onTap: () => _open('/admin/students/new')),
            AdminMenuCard(icon: Icons.person_add_outlined, title: 'Tambah dosen', onTap: () => _open('/admin/lecturers/new')),
            ListRow(
              leading: const Icon(Icons.lock_reset_rounded),
              title: Text('Permintaan reset password', style: AppText.bodyMedium),
              // Ada yang menunggu: teks amber berikon; kosong: teks sekunder biasa.
              subtitle: pending == 0 ? const Text('Tidak ada yang menunggu') : StatusText(text: '$pending menunggu', icon: Icons.schedule_rounded, color: AppColors.amber),
              onTap: () => _open('/admin/reset-requests'),
            ),
          ],
        ),
      ],
    );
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
            padding: const EdgeInsets.fromLTRB(AppSpacing.gutter, AppSpacing.s24, AppSpacing.gutter, AppSpacing.s32),
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('${greeting(DateTime.now())},', style: AppText.caption),
                        Text(user['name']?.toString() ?? '-', style: AppText.display, maxLines: 1, overflow: TextOverflow.ellipsis),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpacing.s12),
                  ProfileAvatar(name: user['name']?.toString(), photo: auth.photoBytes, size: 40),
                ],
              ),
              const SizedBox(height: AppSpacing.s24),
              _content(),
              const SizedBox(height: AppSpacing.section),
              HomeInfoSection(service: widget.homeService, refreshToken: refreshToken),
            ],
          ),
        ),
      ),
    );
  }
}
