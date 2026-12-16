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
import '../../core/widgets/section_header.dart';
import '../../core/widgets/fade_slide_in.dart';
import '../../core/widgets/assignment_status.dart';
import 'package:provider/provider.dart';
import '../../services/student_service.dart';
import '../../services/home_service.dart';
import '../home/home_info_section.dart';
import '../home/announcement_bell.dart';
import '../../services/announcement_seen_store.dart';
import '../../core/formatters.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/home_header.dart';
import '../home/home_stats.dart';

class HomeScreen extends StatefulWidget {
  // Dapat diganti saat pengujian.
  final StudentService? service;
  final HomeService? homeService;
  final AnnouncementSeenStore? seenStore;
  const HomeScreen({super.key, this.service, this.homeService, this.seenStore});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with AnnouncementBell {
  @override
  late final AnnouncementSeenStore seenStore = widget.seenStore ?? AnnouncementSeenStore();
  late final service = widget.service ?? StudentService();
  bool loading = true;
  String? error;
  List<dynamic> assignments = [];
  int refreshToken = 0;

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    setState(() { loading = true; error = null; refreshToken++; });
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
      return const Column(children: [SkeletonCard(), SizedBox(height: AppSpacing.s12), SkeletonCard()]);
    }
    if (error != null) return ErrorState(message: error!, onRetry: _load);
    if (assignments.isEmpty) {
      return const EmptyState(icon: Icons.task_alt_rounded, title: 'Tidak ada tugas untuk saat ini.', description: 'Belum ada tugas yang perlu ditinjau.');
    }
    // Satu grup untuk semua tugas, bukan satu kartu per tugas.
    return ListGroup(children: [
      for (final (index, raw) in assignments.indexed)
        FadeSlideIn(delay: (index * 0.1).clamp(0, 0.5), child: _AssignmentCard(item: Map<String, dynamic>.from(raw))),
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
            padding: const EdgeInsets.only(bottom: AppSpacing.s32),
            children: [
              HomeHeader(
                greeting: homeGreeting(DateTime.now(), user['name']?.toString()),
                hasNew: hasNewAnnouncements,
                onBell: openAnnouncements,
                avatar: headerAvatar(auth),
                summary: StatSummaryLine(items: studentStats(user, loading ? const [] : assignments)),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(AppSpacing.gutter, AppSpacing.s24, AppSpacing.gutter, 0),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  // Identitas akademik dalam satu kartu.
                  AppCard(
                    child: KeyValueRow(flex: const [2, 3], children: [
                      KeyValue(label: 'NIM', value: (user['nim'] ?? user['identifier'] ?? '-').toString(), isData: true),
                      KeyValue(label: 'Program studi', value: user['studyProgram']?.toString() ?? '-'),
                    ]),
                  ),
                  const SizedBox(height: AppSpacing.s24),
                  HomeInfoSection(service: widget.homeService, showSchedule: true, refreshToken: refreshToken, onAnnouncements: onAnnouncements),
                  const SizedBox(height: AppSpacing.s24),
                  const SectionHeader(title: 'Tugas terbaru'),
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

/// Baris tugas: kolom tanggal deadline, kode·nama MK, judul, dan status (deskripsi ada di Detail Tugas).
class _AssignmentCard extends StatelessWidget {
  final Map<String, dynamic> item;
  const _AssignmentCard({required this.item});

  @override
  Widget build(BuildContext context) {
    final deadline = parseDeadline(item['deadline']);
    final status = item['status']?.toString();
    return AssignmentRow(
      onTap: () => context.push('/assignments/${item['id']}'),
      courseLabel: '${item['courseCode']} · ${item['courseName']}',
      title: item['title']?.toString() ?? '',
      deadline: deadline,
      deadlineLabel: 'Deadline: ${formatDateTime(deadline)}',
      urgent: AssignmentRow.isUrgent(deadline, status),
      footer: AssignmentStatus(status: status),
    );
  }
}
