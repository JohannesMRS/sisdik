import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import '../../core/widgets/tonal_icon.dart';
import 'package:go_router/go_router.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';
import '../../core/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/key_value.dart';
import '../../core/widgets/list_group.dart';
import '../../core/widgets/confirm_dialog.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/error_state.dart';
import '../../core/widgets/skeleton_box.dart';
import '../../core/widgets/status_text.dart';
import '../../core/widgets/section_header.dart';
import '../../core/widgets/secondary_button.dart';
import '../../core/widgets/profile_avatar.dart';
import '../../services/lecturer_service.dart';
import '../../core/formatters.dart';

class LecturerSubmissionListScreen extends StatefulWidget {
  final String assignmentId;
  // Dapat diganti saat pengujian.
  final LecturerService? service;
  const LecturerSubmissionListScreen({super.key, required this.assignmentId, this.service});
  @override
  State<LecturerSubmissionListScreen> createState() => _LecturerSubmissionListScreenState();
}

class _LecturerSubmissionListScreenState extends State<LecturerSubmissionListScreen> {
  late final service = widget.service ?? LecturerService();
  bool loading = true;
  String? error;
  Map<String, dynamic>? data;

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    setState(() { loading = true; error = null; });
    try { data = await service.getSubmissions(widget.assignmentId); }
    on DioException catch (e) { error = ApiClient.mapError(e); }
    finally { if (mounted) setState(() => loading = false); }
  }

  Future<void> _openAttachment() async {
    try {
      final downloaded = await service.downloadAttachment(widget.assignmentId);
      final directory = await getApplicationDocumentsDirectory();
      final file = File('${directory.path}/${downloaded['filename']}');
      await file.writeAsBytes(List<int>.from(downloaded['bytes']));
      await OpenFilex.open(file.path);
    } on DioException catch (e) { setState(() => error = ApiClient.mapError(e)); }
    catch (_) { setState(() => error = 'File tidak dapat dibuka.'); }
  }

  Future<void> _delete() async {
    final confirmed = await ConfirmDialog.show(context, title: 'Hapus tugas', content: 'Hapus tugas ini?', actionLabel: 'Hapus', destructive: true);
    if (!confirmed) return;
    try { await service.deleteAssignment(widget.assignmentId); if (mounted) context.pop(); }
    on DioException catch (e) { setState(() => error = ApiClient.mapError(e)); }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Pengumpulan')),
    body: loading
      ? const Padding(padding: EdgeInsets.all(AppSpacing.gutter), child: SkeletonCard())
      : error != null && data == null
        ? ErrorState(message: error!, onRetry: _load)
        : data == null
          ? const EmptyState(title: 'Tugas tidak tersedia.', description: '')
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(padding: const EdgeInsets.fromLTRB(AppSpacing.gutter, AppSpacing.s8, AppSpacing.gutter, AppSpacing.s32), children: [
                Text('${data!['assignment']['courseCode']} · ${data!['assignment']['courseName']}', style: AppText.caption),
                const SizedBox(height: AppSpacing.s4),
                Text(data!['assignment']['title']?.toString() ?? '', style: AppText.title),
                const SizedBox(height: AppSpacing.s16),
                KeyValue(label: 'Deadline', value: formatDateTime(parseDeadline(data!['assignment']['deadline'])), isData: true),
                if ((data!['assignment']['description']?.toString() ?? '').isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.s16),
                  Text('Soal / instruksi', style: AppText.label),
                  const SizedBox(height: AppSpacing.s4),
                  SelectableText(data!['assignment']['description'].toString(), style: AppText.body),
                ],
                if (data!['assignment']['attachment'] is Map) ...[
                  const SizedBox(height: AppSpacing.s16),
                  ListGroup(children: [
                    ListRow(
                      onTap: _openAttachment,
                      leading: const Icon(Icons.attach_file_rounded),
                      leadingTone: Tone.secondary,
                      title: Text(data!['assignment']['attachment']['filename']?.toString() ?? ''),
                      subtitle: const Text('Lampiran soal'),
                      trailing: const Icon(Icons.download_rounded, color: AppColors.inkMuted, size: 20, semanticLabel: 'Unduh lampiran'),
                    ),
                  ]),
                ],
                const SizedBox(height: AppSpacing.s24),
                Row(children: [
                  Expanded(child: SecondaryButton(label: 'Ubah', icon: Icons.edit_outlined, onPressed: () async {
                    // Muat ulang setelah form ditutup agar judul/deadline terbaru langsung tampil.
                    await context.push('/lecturer/assignments/${widget.assignmentId}/edit');
                    if (mounted) await _load();
                  })),
                  const SizedBox(width: AppSpacing.s12),
                  Expanded(child: SecondaryButton(label: 'Hapus', icon: Icons.delete_outline_rounded, destructive: true, onPressed: _delete)),
                ]),
                if (error != null) ...[
                  const SizedBox(height: AppSpacing.s12),
                  StatusText(text: error!, icon: Icons.error_outline_rounded, color: AppColors.danger),
                ],
                const SizedBox(height: AppSpacing.section),
                Builder(builder: (_) {
                  final students = List<dynamic>.from(data!['students'] as List? ?? []);
                  final summary = Map<String, dynamic>.from(data!['summary'] as Map? ?? {});
                  return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    const SectionHeader(title: 'Pengumpulan mahasiswa'),
                    Text('${summary['submittedCount'] ?? 0}/${summary['memberCount'] ?? 0} mengumpulkan · ${summary['gradedCount'] ?? 0} dinilai', style: _metaStyle),
                    const SizedBox(height: AppSpacing.s8),
                    if (students.isEmpty)
                      const EmptyState(icon: Icons.groups_2_outlined, title: 'Belum ada anggota kelas.', description: '')
                    else
                      ListGroup(children: [
                        for (final item in students)
                          Builder(builder: (_) {
                            final row = Map<String, dynamic>.from(item);
                            final submission = row['submission'] is Map ? Map<String, dynamic>.from(row['submission']) : null;
                            final grade = row['grade'] is Map ? Map<String, dynamic>.from(row['grade']) : null;
                            final (String label, IconData icon, Color color) status = grade != null
                              ? ('Nilai ${formatScore(grade['score'])}', Icons.grade_rounded, AppColors.success)
                              : submission != null
                                ? ('Belum dinilai', Icons.pending_actions_rounded, AppColors.amber)
                                : ('Belum mengumpulkan', Icons.hourglass_empty_rounded, AppColors.inkMuted);
                            return ListRow(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              onTap: () async {
                                final saved = await context.push<bool>('/lecturer/assignments/${widget.assignmentId}/students/${row['studentId']}');
                                if (saved == true && mounted) await _load();
                              },
                              leading: ProfileAvatar(name: row['name']?.toString(), size: 32),
                              title: Text(row['name']?.toString() ?? ''),
                              subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                Wrap(spacing: AppSpacing.s4, children: [
                                  Text('NIM ${row['nim']}${submission == null ? '' : ' ·'}', style: _metaStyle),
                                  if (submission != null) Text(formatDateTime(parseDeadline(submission['submittedAt'])), style: _metaStyle),
                                ]),
                                if (row['removed'] == true) Text('Sudah dikeluarkan dari kelas', style: _metaStyle),
                                const SizedBox(height: AppSpacing.s4),
                                StatusText(text: status.$1, icon: status.$2, color: status.$3),
                              ]),
                            );
                          }),
                      ]),
                  ]);
                }),
              ]),
            ),
  );
}

/// Meta baris pengumpulan: teks pendukung dengan angka tabular.
final _metaStyle = AppText.caption.copyWith(fontFeatures: const [FontFeature.tabularFigures()]);
