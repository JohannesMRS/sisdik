import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../core/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/error_state.dart';
import '../../core/widgets/skeleton_box.dart';
import '../../providers/auth_provider.dart';
import '../../core/widgets/status_text.dart';
import '../../core/widgets/section_header.dart';
import '../../core/widgets/profile_avatar.dart';
import '../../core/widgets/info_tile.dart';
import '../../core/widgets/fade_slide_in.dart';
import 'package:provider/provider.dart';
import '../../services/lecturer_service.dart';
import '../../services/student_service.dart';
import '../../core/formatters.dart';

class LecturerHomeScreen extends StatefulWidget {
  // Dapat diganti saat pengujian.
  final LecturerService? service;
  final StudentService? profileService;
  const LecturerHomeScreen({super.key, this.service, this.profileService});
  @override
  State<LecturerHomeScreen> createState() => _LecturerHomeScreenState();
}

class _LecturerHomeScreenState extends State<LecturerHomeScreen> {
  late final service = widget.service ?? LecturerService();
  // GET /me berlaku untuk semua peran; layanannya kebetulan berada di StudentService.
  late final profileService = widget.profileService ?? StudentService();
  int? courseCount;
  bool loading = true;
  String? error;
  List<dynamic> assignments = [];

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    setState(() { loading = true; error = null; });
    try {
      // Profil dimuat ulang bersamaan agar data terbaru tampil tanpa login ulang.
      final profileUpdate = _refreshProfile();
      final results = await Future.wait([service.getHomeAssignments(), service.getCourses()]);
      await profileUpdate;
      assignments = results[0];
      courseCount = results[1].length;
    }
    on DioException catch (e) { error = ApiClient.mapError(e); }
    finally { if (mounted) setState(() => loading = false); }
  }

  Future<void> _refreshProfile() async {
    try {
      final profile = await profileService.getProfile();
      if (mounted) context.read<AuthProvider>().applyProfile(profile);
    } catch (_) {
      // Gagal memuat profil tidak menghalangi Dashboard; data terakhir tetap ditampilkan.
    }
  }

  Widget _assignments() {
    if (loading) return const Column(children: [SkeletonCard(), SizedBox(height: AppSpacing.md), SkeletonCard()]);
    if (error != null) return ErrorState(message: error!, onRetry: _load);
    if (assignments.isEmpty) {
      return const EmptyState(icon: Icons.post_add_rounded, title: 'Belum ada tugas yang dibuat.', description: 'Buat tugas dari mata kuliah yang Anda ampu.');
    }
    return Column(children: [
      for (final (index, item) in assignments.indexed)
        Builder(builder: (_) {
          final row = Map<String, dynamic>.from(item);
          return Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.md),
            child: FadeSlideIn(
              delay: (index * 0.1).clamp(0, 0.5),
              child: AppCard(
                onTap: () async {
                  // Muat ulang setelah kembali: tugas bisa diubah atau dihapus di layar pengumpulan.
                  await context.push('/lecturer/submissions/${row['id']}');
                  if (mounted) await _load();
                },
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${row['courseCode']} · ${row['courseName']}', style: AppText.support.copyWith(color: AppColors.primary, fontWeight: FontWeight.w500)),
                  const SizedBox(height: AppSpacing.xs),
                  Text(row['title']?.toString() ?? '', style: AppText.cardHeading),
                  const SizedBox(height: AppSpacing.md),
                  Row(children: [
                    const Icon(Icons.schedule_rounded, size: 16, color: AppColors.textSecondary),
                    const SizedBox(width: AppSpacing.xs),
                    Expanded(child: Text('Deadline: ${formatDateTime(parseDeadline(row['deadline']))}', style: AppText.support)),
                  ]),
                  const SizedBox(height: AppSpacing.sm),
                  StatusText(text: '${row['submissionCount']} pengumpulan', icon: Icons.assignment_turned_in_rounded, color: AppColors.primary),
                ]),
              ),
            ),
          );
        }),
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
              AppCard(child: Row(children: [
                Expanded(child: InfoTile(label: 'NIP', value: (user['nip'] ?? user['identifier'] ?? '-').toString(), icon: Icons.badge_rounded)),
                const SizedBox(width: AppSpacing.md),
                Expanded(child: InfoTile(label: 'Mata kuliah diampu', value: courseCount?.toString() ?? '-', icon: Icons.menu_book_rounded)),
              ])),
              const SizedBox(height: AppSpacing.xl),
              const SectionHeader(title: 'Tugas yang Anda buat'),
              _assignments(),
            ],
          ),
        ),
      ),
    );
  }
}
