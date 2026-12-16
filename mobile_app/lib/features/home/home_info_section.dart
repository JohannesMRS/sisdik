import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../core/formatters.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/list_group.dart';
import '../../core/widgets/section_header.dart';
import '../../core/widgets/tonal_icon.dart';
import '../../services/home_service.dart';
import '../announcements/announcement_tile.dart';

/// Kartu Beranda Fase 4A dari satu permintaan GET /home: jadwal hari ini (mahasiswa/dosen),
/// pengumuman terbaru, dan agenda terdekat. Gagal memuat tidak menutup Beranda.
/// Ganti `refreshToken` untuk memuat ulang (mis. saat Beranda ditarik).
class HomeInfoSection extends StatefulWidget {
  final HomeService? service;
  final bool showSchedule;
  final int refreshToken;
  // Menerima daftar pengumuman setiap kali dimuat (untuk lonceng Beranda).
  final ValueChanged<List<dynamic>>? onAnnouncements;
  const HomeInfoSection({super.key, this.service, this.showSchedule = false, this.refreshToken = 0, this.onAnnouncements});
  @override
  State<HomeInfoSection> createState() => _HomeInfoSectionState();
}

class _HomeInfoSectionState extends State<HomeInfoSection> {
  late final service = widget.service ?? HomeService();
  Map<String, dynamic>? data;
  bool failed = false;

  @override
  void initState() { super.initState(); _load(); }

  @override
  void didUpdateWidget(HomeInfoSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshToken != widget.refreshToken) _load();
  }

  Future<void> _load() async {
    try {
      final loaded = await service.getHome();
      if (mounted) setState(() { data = loaded; failed = false; });
      if (mounted) widget.onAnnouncements?.call(_list('announcements'));
    } on DioException catch (_) {
      if (mounted) setState(() => failed = true);
    }
  }

  List<dynamic> _list(String key) => List<dynamic>.from(data?[key] as List? ?? const []);

  Widget _muted(String text) => Text(text, style: AppText.body.copyWith(color: AppColors.inkMuted));

  @override
  Widget build(BuildContext context) {
    if (failed) return Text('Informasi Beranda belum dapat dimuat. Tarik untuk mencoba lagi.', style: AppText.caption);
    if (data == null) return Text('Memuat informasi…', style: AppText.caption);
    final schedule = _list('todaySchedule');
    final announcements = _list('announcements');
    final events = _list('events');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.showSchedule) ...[
          const SectionHeader(title: 'Jadwal hari ini'),
          if (schedule.isEmpty)
            _muted('Tidak ada kuliah hari ini.')
          else
            ListGroup(children: [
              for (final item in schedule)
                ListRow(
                  leading: const Icon(Icons.schedule_rounded),
                  leadingTone: Tone.secondary,
                  title: Text('${item['startTime']}–${item['endTime']} · ${item['courseCode']} · ${item['room']}',
                    style: AppText.bodyMedium.copyWith(fontFeatures: const [FontFeature.tabularFigures()])),
                  subtitle: Text('${item['courseName']} · ${item['classLabel']}', style: AppText.caption),
                ),
            ]),
          const SizedBox(height: AppSpacing.section),
        ],
        SectionHeader(title: 'Pengumuman', actionLabel: 'Lihat semua', onAction: () => context.push('/announcements')),
        if (announcements.isEmpty)
          _muted('Belum ada pengumuman.')
        else
          ListGroup(children: [
            for (final raw in announcements)
              Builder(builder: (_) {
                final item = Map<String, dynamic>.from(raw as Map);
                return AnnouncementTile(item: item, onTap: () async {
                  await context.push('/announcements/detail', extra: item);
                  if (mounted) await _load();
                });
              }),
          ]),
        const SizedBox(height: AppSpacing.section),
        SectionHeader(title: 'Agenda akademik', actionLabel: 'Kalender', onAction: () => context.push('/calendar')),
        if (events.isEmpty)
          _muted('Tidak ada agenda terdekat.')
        else
          ListGroup(children: [
            for (final item in events)
              ListRow(
                leading: Icon(eventKindIcon(item['kind']?.toString())),
                leadingTone: Tone.gold,
                title: Text(item['title']?.toString() ?? '-'),
                subtitle: Text('${eventKindLabels[item['kind']] ?? 'Agenda'} · ${formatDateRange(item['startsOn'], item['endsOn'])}', style: AppText.caption),
              ),
          ]),
      ],
    );
  }
}

/// Ikon per jenis agenda (dipakai Beranda dan Kalender).
IconData eventKindIcon(String? kind) => switch (kind) {
  'uts' || 'uas' => Icons.edit_note_rounded,
  'libur' => Icons.beach_access_outlined,
  'kuliah' => Icons.school_outlined,
  _ => Icons.event_outlined,
};
