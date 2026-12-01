import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';
import '../../core/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/confirm_dialog.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/error_state.dart';
import '../../core/widgets/primary_button.dart';
import '../../core/widgets/skeleton_box.dart';
import '../../services/lecturer_service.dart';
import '../../core/formatters.dart';

class LecturerSubmissionListScreen extends StatefulWidget {
  final String assignmentId;
  const LecturerSubmissionListScreen({super.key, required this.assignmentId});
  @override
  State<LecturerSubmissionListScreen> createState() => _LecturerSubmissionListScreenState();
}

class _LecturerSubmissionListScreenState extends State<LecturerSubmissionListScreen> {
  final service = LecturerService();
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

  Future<void> _openFile(Map<String, dynamic> submission) async {
    try {
      final downloaded = await service.downloadSubmission(submission['id'].toString());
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
      ? const Padding(padding: EdgeInsets.all(16), child: SkeletonCard())
      : error != null && data == null
        ? ErrorState(message: error!, onRetry: _load)
        : data == null
          ? const EmptyState(title: 'Tugas tidak tersedia.', description: '')
          : ListView(padding: const EdgeInsets.all(16), children: [
              Text(data!['assignment']['title']?.toString() ?? '', style: const TextStyle(fontFamily: 'Manrope', fontSize: 20, fontWeight: FontWeight.w700)),
              Text('${data!['assignment']['courseCode']} · ${data!['assignment']['courseName']}'),
              Text('Deadline: ${formatDateTime(parseDeadline(data!['assignment']['deadline']))}'),
              const SizedBox(height: 20),
              if (error != null) Text(error!, style: const TextStyle(color: Color(0xFFDC2626))),
              const SizedBox(height: 8),
              Builder(builder: (_) {
                final submissions = List<dynamic>.from(data!['submissions'] as List? ?? []);
                if (submissions.isEmpty) return const Text('Belum ada mahasiswa yang mengumpulkan.');
                return Column(children: [for (final item in submissions)
                  Builder(builder: (_) {
                    final submission = Map<String, dynamic>.from(item);
                    return Padding(padding: const EdgeInsets.only(bottom: 12), child: AppCard(
                      onTap: () => _openFile(submission),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(submission['studentName']?.toString() ?? '', style: const TextStyle(fontWeight: FontWeight.w700)),
                        Text('NIM: ${submission['nim']}'),
                        Text(formatDateTime(parseDeadline(submission['submittedAt']))),
                        Text(submission['status']?.toString() ?? ''),
                        Text(submission['originalFilename']?.toString() ?? '', style: const TextStyle(color: AppTheme.accent)),
                        if (submission['isLatest'] == true) const Text('Versi terbaru'),
                      ]),
                    ));
                  })]);
              }),
              const SizedBox(height: 12),
              OutlinedButton(onPressed: () async {
                // Muat ulang setelah form ditutup agar judul/deadline terbaru langsung tampil.
                await context.push('/lecturer/courses/${data!['assignment']['courseId']}/assignments/${widget.assignmentId}/edit');
                if (mounted) await _load();
              }, child: const Text('Ubah Tugas')),
              const SizedBox(height: 8),
              PrimaryButton(label: 'Hapus Tugas', onPressed: _delete),
            ]),
  );
}
