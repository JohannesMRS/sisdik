import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/list_group.dart';
import '../../core/widgets/section_header.dart';
import '../../services/announcement_service.dart';
import 'announcement_tile.dart';

/// "Pengumuman kelas" di detail kelas. Dosen pengampu mendapat tombol "Buat" ber-sasaran kelas ini.
/// Gagal memuat tidak menutup detail kelas; bagian ini cukup menampilkan pesan singkat.
class ClassAnnouncementsSection extends StatefulWidget {
  final String classId;
  final String classLabel;
  final bool canCreate;
  final AnnouncementService? service;
  const ClassAnnouncementsSection({super.key, required this.classId, required this.classLabel, this.canCreate = false, this.service});
  @override
  State<ClassAnnouncementsSection> createState() => _ClassAnnouncementsSectionState();
}

class _ClassAnnouncementsSectionState extends State<ClassAnnouncementsSection> {
  late final service = widget.service ?? AnnouncementService();
  List<dynamic>? items;
  bool failed = false;

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    try {
      final loaded = await service.forClass(widget.classId);
      if (mounted) setState(() { items = loaded; failed = false; });
    } on DioException catch (_) {
      if (mounted) setState(() => failed = true);
    }
  }

  Future<void> _create() async {
    await context.push('/announcements/new', extra: {'classId': widget.classId, 'classLabel': widget.classLabel});
    if (mounted) await _load();
  }

  Future<void> _open(Map<String, dynamic> item) async {
    await context.push('/announcements/detail', extra: item);
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      SectionHeader(title: 'Pengumuman kelas', actionLabel: widget.canCreate ? 'Buat' : null, onAction: widget.canCreate ? _create : null),
      if (failed)
        Text('Pengumuman kelas belum dapat dimuat.', style: AppText.caption)
      else if (items == null)
        Text('Memuat pengumuman…', style: AppText.caption)
      else if (items!.isEmpty)
        Text('Belum ada pengumuman kelas.', style: AppText.body.copyWith(color: AppColors.inkMuted))
      else
        ListGroup(children: [
          for (final raw in items!.take(3))
            Builder(builder: (_) {
              final item = Map<String, dynamic>.from(raw as Map);
              return AnnouncementTile(item: item, onTap: () => _open(item));
            }),
        ]),
    ],
  );
}
