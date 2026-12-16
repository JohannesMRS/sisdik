import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../core/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/assignment_row.dart';
import '../../core/widgets/key_value.dart';
import '../../core/widgets/list_group.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/error_state.dart';
import '../../core/widgets/skeleton_box.dart';
import '../../providers/auth_provider.dart';
import '../../core/widgets/status_text.dart';
import '../../core/widgets/section_header.dart';
import '../../core/widgets/fade_slide_in.dart';
import 'package:provider/provider.dart';
import '../../services/lecturer_service.dart';
import '../../services/home_service.dart';
import '../home/home_info_section.dart';
import '../home/announcement_bell.dart';
import '../../services/announcement_seen_store.dart';
import '../../services/student_service.dart';
import '../../core/formatters.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/home_header.dart';
import '../../core/widgets/tonal_icon.dart';
import '../home/home_stats.dart';

class LecturerHomeScreen extends StatefulWidget {
  // Dapat diganti saat pengujian.
  final LecturerService? service;
  final StudentService? profileService;
  final HomeService? homeService;
  final AnnouncementSeenStore? seenStore;
  const LecturerHomeScreen({super.key, this.service, this.profileService, this.homeService, this.seenStore});
  @override
  State<LecturerHomeScreen> createState() => _LecturerHomeScreenState();
}

class _LecturerHomeScreenState extends State<LecturerHomeScreen> with AnnouncementBell {
  @override
  late final AnnouncementSeenStore seenStore = widget.seenStore ?? AnnouncementSeenStore();
  late final service = widget.service ?? LecturerService();
  // GET /me berlaku untuk semua peran; layanannya kebetulan berada di StudentService.
  late final profileService = widget.profileService ?? StudentService();
  int? courseCount;
  bool loading = true;
  String? error;
  List<dynamic> assignments = [];
  int refreshToken = 0;

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    setState(() { loading = true; error = null; refreshToken++; });
    try {
      // Profil dimuat ulang bersamaan agar data terbaru tampil tanpa login ulang.
      final profileUpdate = _refreshProfile();
      final results = await Future.wait([service.getHomeAssignments(), service.getClasses()]);
      await profileUpdate;
      assignments = results[0];
      // Hanya kelas pada periode aktif yang dihitung.
      courseCount = results[1].where((c) => (c['period'] as Map?)?['isActive'] == true).length;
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
    if (loading) return const Column(children: [SkeletonCard(), SizedBox(height: AppSpacing.s12), SkeletonCard()]);
    if (error != null) return ErrorState(message: error!, onRetry: _load);
    if (assignments.isEmpty) {
      return const EmptyState(icon: Icons.post_add_rounded, title: 'Belum ada tugas yang dibuat.', description: 'Buat tugas dari kelas yang Anda ampu.');
    }
    // Satu grup untuk semua tugas; jumlah pengumpulan sebagai meta netral.
    return ListGroup(children: [
      for (final (index, item) in assignments.indexed)
        Builder(builder: (_) {
          final row = Map<String, dynamic>.from(item);
          final deadline = parseDeadline(row['deadline']);
          return FadeSlideIn(
            delay: (index * 0.1).clamp(0, 0.5),
            child: AssignmentRow(
              onTap: () async {
                // Muat ulang setelah kembali: tugas bisa diubah atau dihapus di layar pengumpulan.
                await context.push('/lecturer/submissions/${row['id']}');
                if (mounted) await _load();
              },
              courseLabel: '${row['courseCode']} · ${row['courseName']}${row['classGroupName'] == null ? '' : ' · ${row['classGroupName']}'}',
              title: row['title']?.toString() ?? '',
              deadline: deadline,
              deadlineLabel: 'Deadline: ${formatDateTime(deadline)}',
              footer: StatusText(text: '${row['submissionCount']} pengumpulan', icon: Icons.assignment_turned_in_outlined, color: AppColors.inkMuted),
            ),
          );
        }),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final user = auth.user ?? const {};
    final isKaprodi = (user['positions'] as List? ?? []).any((p) => (p as Map)['position'] == 'kaprodi');
    return Scaffold(
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _load,
          child: ListView(
            padding: const EdgeInsets.only(bottom: AppSpacing.s32),
            children: [
              HomeHeader(
                greeting: homeGreeting(DateTime.now(), user['name']?.toString()),
                hasNew: hasNewAnnouncements,
                onBell: openAnnouncements,
                avatar: headerAvatar(auth),
                summary: StatSummaryLine(items: lecturerStats(courseCount, loading || error != null ? null : assignments.length)),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(AppSpacing.gutter, AppSpacing.s24, AppSpacing.gutter, 0),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  // NIP 18 digit dalam kartu identitas.
                  AppCard(
                    child: KeyValue(label: 'NIP', value: (user['nip'] ?? user['identifier'] ?? '-').toString(), isData: true),
                  ),
                  // Menu pengesahan hanya untuk dosen yang sedang menjabat Kaprodi.
                  if (isKaprodi) ...[
                    const SizedBox(height: AppSpacing.s16),
                    ListGroup(children: [
                      ListRow(
                        leading: const Icon(Icons.verified_rounded),
                        leadingTone: Tone.success,
                        title: const Text('Pengesahan Nilai'),
                        subtitle: Text('Sahkan nilai akhir dan revisi prodi Anda', style: AppText.caption.copyWith(color: AppColors.inkMuted)),
                        onTap: () => context.push('/lecturer/grade-approvals'),
                      ),
                    ]),
                  ],
                  const SizedBox(height: AppSpacing.s24),
                  HomeInfoSection(service: widget.homeService, showSchedule: true, refreshToken: refreshToken, onAnnouncements: onAnnouncements),
                  const SizedBox(height: AppSpacing.s24),
                  const SectionHeader(title: 'Tugas yang Anda buat'),
                  _assignments(),
                ]),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
