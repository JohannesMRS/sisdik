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
import '../../core/widgets/section_header.dart';
import '../../core/widgets/profile_avatar.dart';
import '../../core/widgets/info_tile.dart';
import '../../core/widgets/fade_slide_in.dart';
import '../../core/widgets/assignment_status.dart';
import 'package:provider/provider.dart';
import '../../services/student_service.dart';
import '../../core/formatters.dart';

class HomeScreen extends StatefulWidget {
  // Dapat diganti saat pengujian.
  final StudentService? service;
  const HomeScreen({super.key, this.service});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late final service = widget.service ?? StudentService();
  bool loading = true;
  String? error;
  List<dynamic> assignments = [];

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    setState(() { loading = true; error = null; });
    try {
      // Profil dimuat ulang bersamaan agar IPK/prodi terbaru tampil tanpa login ulang.
      final profileUpdate = _refreshProfile();
      assignments = await service.getHomeAssignments();
      await profileUpdate;
    } on DioException catch (exception) {
      error = ApiClient.mapError(exception);
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> _refreshProfile() async {
    try {
      final profile = await service.getProfile();
      if (mounted) context.read<AuthProvider>().applyProfile(profile);
    } catch (_) {
      // Gagal memuat profil tidak menghalangi Dashboard; data terakhir tetap ditampilkan.
    }
  }

  Widget _assignments() {
    if (loading) {
      return const Column(children: [SkeletonCard(), SizedBox(height: AppSpacing.md), SkeletonCard()]);
    }
    if (error != null) return ErrorState(message: error!, onRetry: _load);
    if (assignments.isEmpty) {
      return const EmptyState(icon: Icons.task_alt_rounded, title: 'Tidak ada tugas untuk saat ini.', description: 'Belum ada tugas yang perlu ditinjau.');
    }
    return Column(children: [
      for (final (index, raw) in assignments.indexed) ...[
        if (index > 0) const SizedBox(height: AppSpacing.md),
        FadeSlideIn(delay: (index * 0.1).clamp(0, 0.5), child: _AssignmentCard(item: Map<String, dynamic>.from(raw))),
      ],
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
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('${greeting(DateTime.now())},', style: AppText.support),
                    Text(user['name']?.toString() ?? '-', style: AppText.pageHeading, maxLines: 1, overflow: TextOverflow.ellipsis),
                  ]),
                ),
              ]),
              const SizedBox(height: AppSpacing.xl),
              AppCard(
                child: Column(children: [
                  InfoTile(label: 'NIM', value: (user['nim'] ?? user['identifier'] ?? '-').toString(), icon: Icons.badge_rounded),
                  const Divider(height: AppSpacing.xl),
                  Row(children: [
                    Expanded(flex: 3, child: InfoTile(label: 'Program studi', value: user['studyProgram']?.toString() ?? '-', icon: Icons.school_rounded)),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(flex: 2, child: InfoTile(label: 'IPK', value: formatGpa(user['gpa']), icon: Icons.insights_rounded)),
                  ]),
                ]),
              ),
              const SizedBox(height: AppSpacing.xl),
              const SectionHeader(title: 'Tugas terbaru'),
              _assignments(),
            ],
          ),
        ),
      ),
    );
  }
}

class _AssignmentCard extends StatelessWidget {
  final Map<String, dynamic> item;
  const _AssignmentCard({required this.item});

  @override
  Widget build(BuildContext context) => AppCard(
    onTap: () => context.push('/assignments/${item['id']}'),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('${item['courseCode']} · ${item['courseName']}', style: AppText.support.copyWith(color: AppColors.primary, fontWeight: FontWeight.w500)),
      const SizedBox(height: AppSpacing.xs),
      Text(item['title']?.toString() ?? '', style: AppText.cardHeading),
      if ((item['description']?.toString() ?? '').isNotEmpty) ...[
        const SizedBox(height: AppSpacing.xs),
        Text(item['description'].toString(), maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.body.copyWith(color: AppColors.textSecondary)),
      ],
      const SizedBox(height: AppSpacing.md),
      Row(children: [
        const Icon(Icons.schedule_rounded, size: 16, color: AppColors.textSecondary),
        const SizedBox(width: AppSpacing.xs),
        Expanded(child: Text('Deadline: ${formatDateTime(parseDeadline(item['deadline']))}', style: AppText.support)),
      ]),
      const SizedBox(height: AppSpacing.sm),
      AssignmentStatus(status: item['status']?.toString()),
    ]),
  );
}
