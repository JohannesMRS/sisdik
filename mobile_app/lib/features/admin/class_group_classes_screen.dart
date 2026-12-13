import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../core/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/error_state.dart';
import '../../core/widgets/list_group.dart';
import '../../core/widgets/primary_button.dart';
import '../../core/widgets/section_header.dart';
import '../../core/widgets/skeleton_box.dart';
import '../../services/admin_service.dart';

/// Pilihan dosen untuk satu MK yang akan dibuka.
class _Offer {
  final Set<String> lecturerIds = {};
  String? coordinatorId;
  bool get ready => lecturerIds.isNotEmpty && coordinatorId != null && lecturerIds.contains(coordinatorId);
}

/// Kelas rombel di periode aktif + buka kelas baru (centang MK, pilih dosen dan koordinator).
class ClassGroupClassesScreen extends StatefulWidget {
  final String groupId;
  final String? groupName;
  final AdminService? service;
  const ClassGroupClassesScreen({super.key, required this.groupId, this.groupName, this.service});
  @override
  State<ClassGroupClassesScreen> createState() => _ClassGroupClassesScreenState();
}

class _ClassGroupClassesScreenState extends State<ClassGroupClassesScreen> {
  late final service = widget.service ?? AdminService();
  bool loading = true;
  bool saving = false;
  String? error;
  Map<String, dynamic>? data;
  List<dynamic> lecturers = [];
  final Map<String, _Offer> selected = {};

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    setState(() { loading = true; error = null; });
    try {
      final results = await Future.wait([service.getGroupClasses(widget.groupId), service.getLecturers()]);
      data = results[0] as Map<String, dynamic>;
      lecturers = (results[1] as List).where((item) => item['isActive'] != false).toList();
      selected.clear();
    } on DioException catch (e) {
      error = ApiClient.mapError(e);
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  bool get canSave => selected.isNotEmpty && selected.values.every((offer) => offer.ready) && !saving;

  Future<void> _save() async {
    setState(() => saving = true);
    try {
      final result = await service.openClasses(widget.groupId, [
        for (final entry in selected.entries)
          {'courseId': entry.key, 'lecturerIds': entry.value.lecturerIds.toList(), 'coordinatorId': entry.value.coordinatorId},
      ]);
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('${result['created']} kelas dibuka.')));
      await _load();
    } on DioException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(ApiClient.mapError(e))));
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  String _lecturerNames(Map<String, dynamic> item) =>
      (item['lecturers'] as List? ?? const []).map((l) => l['isCoordinator'] == true ? '${l['name']} (Koordinator)' : l['name']).join(', ');

  Widget _offerCard(Map<String, dynamic> course) {
    final id = course['id'].toString();
    final offer = selected[id];
    final chosen = offer != null;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.s12),
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CheckboxListTile(
              key: Key('offer-$id'),
              contentPadding: EdgeInsets.zero,
              value: chosen,
              title: Text('${course['code']} · ${course['name']}', style: AppText.bodyMedium),
              subtitle: Text('${course['credits']} SKS${course['isGeneral'] == true ? ' · MK Umum' : ''}', style: AppText.caption),
              onChanged: (value) => setState(() => value == true ? selected[id] = _Offer() : selected.remove(id)),
            ),
            if (chosen) ...[
              Text('Dosen pengampu', style: AppText.caption),
              const SizedBox(height: AppSpacing.s4),
              Wrap(
                spacing: AppSpacing.s8,
                runSpacing: AppSpacing.s8,
                children: [
                  for (final lecturer in lecturers)
                    FilterChip(
                      label: Text(lecturer['name'].toString()),
                      selected: offer.lecturerIds.contains(lecturer['id'].toString()),
                      onSelected: (on) => setState(() {
                        final lecturerId = lecturer['id'].toString();
                        on ? offer.lecturerIds.add(lecturerId) : offer.lecturerIds.remove(lecturerId);
                        if (!offer.lecturerIds.contains(offer.coordinatorId)) offer.coordinatorId = null;
                      }),
                    ),
                ],
              ),
              if (offer.lecturerIds.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.s12),
                Text('Koordinator', style: AppText.caption),
                const SizedBox(height: AppSpacing.s4),
                Wrap(
                  spacing: AppSpacing.s8,
                  children: [
                    for (final lecturer in lecturers.where((l) => offer.lecturerIds.contains(l['id'].toString())))
                      ChoiceChip(
                        label: Text(lecturer['name'].toString()),
                        selected: offer.coordinatorId == lecturer['id'].toString(),
                        onSelected: (_) => setState(() => offer.coordinatorId = lecturer['id'].toString()),
                      ),
                  ],
                ),
              ],
              if (!offer.ready) ...[
                const SizedBox(height: AppSpacing.s8),
                Text('Pilih dosen dan satu koordinator.', style: AppText.caption.copyWith(color: AppColors.danger)),
              ],
            ],
          ],
        ),
      ),
    );
  }

  Widget _body() {
    final info = data!;
    if (info['period'] == null) {
      return const EmptyState(
        icon: Icons.event_busy_rounded,
        title: 'Belum ada periode aktif. Minta admin jurusan mengaktifkan periode.',
        description: 'Kelas hanya bisa dibuka di periode yang sedang aktif.',
      );
    }
    final classes = List<dynamic>.from(info['classes'] ?? const []);
    final offerable = List<dynamic>.from(info['offerableCourses'] ?? const []);
    return ListView(
      padding: const EdgeInsets.fromLTRB(AppSpacing.gutter, AppSpacing.s8, AppSpacing.gutter, AppSpacing.s32),
      children: [
        Text('${info['period']['label']} · Semester ${info['semester']}', style: AppText.caption),
        const SizedBox(height: AppSpacing.section),
        SectionHeader(title: 'Kelas dibuka (${classes.length})'),
        if (classes.isEmpty)
          const EmptyState(icon: Icons.class_outlined, title: 'Belum ada kelas.', description: 'Centang mata kuliah di bawah untuk membuka kelas.')
        else
          ListGroup(
            children: [
              for (final item in classes)
                ListRow(
                  onTap: () async {
                    await context.push('/admin/classes/${item['id']}');
                    if (mounted) await _load();
                  },
                  title: Text('${item['course']['code']} · ${item['course']['name']}'),
                  subtitle: Text('${_lecturerNames(Map<String, dynamic>.from(item))} · ${item['memberCount']} mahasiswa', style: AppText.caption),
                ),
            ],
          ),
        const SizedBox(height: AppSpacing.section),
        SectionHeader(title: 'Buka kelas baru'),
        if (offerable.isEmpty)
          Text('Semua mata kuliah semester ${info['semester']} sudah dibuka.', style: AppText.caption)
        else ...[
          for (final course in offerable) _offerCard(Map<String, dynamic>.from(course)),
          const SizedBox(height: AppSpacing.s8),
          PrimaryButton(
            key: const Key('openClassesButton'),
            label: selected.isEmpty ? 'Buka kelas' : 'Buka ${selected.length} kelas',
            loading: saving,
            onPressed: canSave ? _save : null,
          ),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(widget.groupName == null ? 'Kelas semester ini' : 'Kelas ${widget.groupName}')),
    body: loading
        ? ListView(padding: const EdgeInsets.all(AppSpacing.gutter), children: const [SkeletonCard()])
        : error != null || data == null
        ? ErrorState(message: error ?? 'Data tidak ditemukan.', onRetry: _load)
        : RefreshIndicator(onRefresh: _load, child: _body()),
  );
}
