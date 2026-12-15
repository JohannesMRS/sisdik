import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../core/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/error_state.dart';
import '../../core/widgets/list_group.dart';
import '../../core/widgets/secondary_button.dart';
import '../../core/widgets/skeleton_box.dart';
import '../../services/announcement_service.dart';
import 'announcement_tile.dart';
import 'announcement_viewer.dart';

/// Daftar pengumuman untuk saya (disematkan dulu, lalu terbaru), berhalaman 20.
/// Admin dan dosen bisa beralih ke "Buatan saya" dan membuat pengumuman baru.
class AnnouncementListScreen extends StatefulWidget {
  final AnnouncementService? service;
  final AnnouncementViewer? viewer;
  const AnnouncementListScreen({super.key, this.service, this.viewer});
  @override
  State<AnnouncementListScreen> createState() => _AnnouncementListScreenState();
}

class _AnnouncementListScreenState extends State<AnnouncementListScreen> {
  late final service = widget.service ?? AnnouncementService();
  late final viewer = widget.viewer ?? AnnouncementViewer.of(context);
  bool mineOnly = false;
  bool loading = true;
  bool loadingMore = false;
  String? error;
  List<dynamic> items = [];
  int page = 1;
  bool hasMore = false;

  @override
  void initState() { super.initState(); _load(); }

  Future<Map<String, dynamic>> _fetch(int target) => mineOnly ? service.mine(page: target) : service.list(page: target);

  Future<void> _load() async {
    setState(() { loading = true; error = null; });
    try {
      final data = await _fetch(1);
      items = List<dynamic>.from(data['items'] as List? ?? const []);
      page = 1;
      hasMore = data['hasMore'] == true;
    } on DioException catch (e) {
      error = ApiClient.mapError(e);
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> _more() async {
    setState(() => loadingMore = true);
    try {
      final data = await _fetch(page + 1);
      items = [...items, ...List<dynamic>.from(data['items'] as List? ?? const [])];
      page += 1;
      hasMore = data['hasMore'] == true;
    } on DioException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(ApiClient.mapError(e))));
    } finally {
      if (mounted) setState(() => loadingMore = false);
    }
  }

  Future<void> _open(Map<String, dynamic> item) async {
    await context.push('/announcements/detail', extra: item);
    if (mounted) await _load();
  }

  Future<void> _create() async {
    await context.push('/announcements/new');
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Pengumuman')),
    floatingActionButton: viewer.canCreate
        ? FloatingActionButton(tooltip: 'Buat pengumuman', onPressed: _create, child: const Icon(Icons.add_rounded))
        : null,
    body: Column(children: [
      if (viewer.canCreate)
        Padding(
          padding: const EdgeInsets.fromLTRB(AppSpacing.gutter, AppSpacing.s8, AppSpacing.gutter, 0),
          child: Row(children: [
            ChoiceChip(label: const Text('Untuk saya'), selected: !mineOnly, onSelected: (_) { setState(() => mineOnly = false); _load(); }),
            const SizedBox(width: AppSpacing.s8),
            ChoiceChip(label: const Text('Buatan saya'), selected: mineOnly, onSelected: (_) { setState(() => mineOnly = true); _load(); }),
          ]),
        ),
      Expanded(
        child: loading
            ? ListView(padding: const EdgeInsets.all(AppSpacing.gutter), children: const [SkeletonCard()])
            : error != null
            ? ErrorState(message: error!, onRetry: _load)
            : items.isEmpty
            ? const EmptyState(icon: Icons.campaign_outlined, title: 'Belum ada pengumuman.', description: '')
            : RefreshIndicator(
                onRefresh: _load,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(AppSpacing.gutter, AppSpacing.s8, AppSpacing.gutter, 96),
                  children: [
                    ListGroup(children: [
                      for (final raw in items)
                        Builder(builder: (_) {
                          final item = Map<String, dynamic>.from(raw as Map);
                          return AnnouncementTile(item: item, onTap: () => _open(item));
                        }),
                    ]),
                    if (hasMore) ...[
                      const SizedBox(height: AppSpacing.s12),
                      SecondaryButton(label: 'Muat lagi', onPressed: loadingMore ? null : _more),
                    ],
                  ],
                ),
              ),
      ),
    ]),
  );
}
