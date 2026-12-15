import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import '../../core/api_client.dart';
import '../../core/formatters.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_bottom_sheet.dart';
import '../../core/widgets/error_state.dart';
import '../../core/widgets/list_group.dart';
import '../../core/widgets/primary_button.dart';
import '../../core/widgets/secondary_button.dart';
import '../../core/widgets/skeleton_box.dart';
import '../../services/grade_service.dart';

/// Rincian satu batch nilai untuk Kaprodi: sahkan atau kembalikan dengan catatan.
class GradeBatchReviewScreen extends StatefulWidget {
  final String batchId;
  final GradeService? service;
  const GradeBatchReviewScreen({super.key, required this.batchId, this.service});
  @override
  State<GradeBatchReviewScreen> createState() => _GradeBatchReviewScreenState();
}

class _GradeBatchReviewScreenState extends State<GradeBatchReviewScreen> {
  late final service = widget.service ?? GradeService();
  Map<String, dynamic>? batch;
  bool loading = true;
  bool busy = false;
  String? error;

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    setState(() { loading = true; error = null; });
    try { batch = await service.getBatch(widget.batchId); }
    on DioException catch (e) { error = ApiClient.mapError(e); }
    finally { if (mounted) setState(() => loading = false); }
  }

  void _done(String message) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
    Navigator.of(context).maybePop(true);
  }

  Future<void> _approve() async {
    final ok = await showDialog<bool>(context: context, builder: (context) => AlertDialog(
      title: const Text('Sahkan nilai?'),
      content: const Text('Setelah disahkan, nilai masuk transkrip dan hanya bisa diubah lewat revisi.'),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Batal')),
        TextButton(onPressed: () => Navigator.of(context).pop(true), child: const Text('Sahkan')),
      ],
    ));
    if (ok != true) return;
    setState(() => busy = true);
    try {
      await service.approveBatch(widget.batchId);
      if (mounted) _done('Nilai disahkan.');
    } on DioException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(ApiClient.mapError(e))));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _return() async {
    final returned = await AppBottomSheet.show<bool>(context, title: 'Kembalikan nilai',
      child: _ReturnSheet(batchId: widget.batchId, service: service));
    if (returned == true && mounted) _done('Nilai dikembalikan.');
  }

  @override
  Widget build(BuildContext context) {
    final klass = batch?['class'] as Map?;
    return Scaffold(
      appBar: AppBar(title: Text(klass == null ? 'Impor nilai lama' : '${klass['courseCode']} · ${klass['classGroupName']}')),
      body: loading
        ? const Padding(padding: EdgeInsets.all(AppSpacing.gutter), child: SkeletonCard())
        : error != null
          ? ErrorState(message: error!, onRetry: _load)
          : ListView(padding: const EdgeInsets.fromLTRB(AppSpacing.gutter, AppSpacing.s8, AppSpacing.gutter, AppSpacing.s32), children: [
              if (klass != null) Text(klass['courseName']?.toString() ?? '', style: AppText.title),
              const SizedBox(height: AppSpacing.s12),
              ListGroup(children: [
                for (final item in batch?['grades'] as List? ?? [])
                  Builder(builder: (_) {
                    final grade = Map<String, dynamic>.from(item as Map);
                    return ListRow(
                      title: Text(grade['name']?.toString() ?? ''),
                      subtitle: Text('${grade['nim']}${klass == null ? ' · ${grade['courseCode']}' : ''}', style: AppText.dataCaption),
                      trailing: Text('${grade['letter']} · ${formatScore(grade['score'])}', style: AppText.bodyMedium),
                    );
                  }),
              ]),
              if (batch?['status'] == 'submitted') ...[
                const SizedBox(height: AppSpacing.s24),
                PrimaryButton(label: 'Sahkan', icon: Icons.verified_rounded, loading: busy, onPressed: busy ? null : _approve),
                const SizedBox(height: AppSpacing.s12),
                SecondaryButton(label: 'Kembalikan', icon: Icons.undo_rounded, onPressed: busy ? null : _return),
              ],
            ]),
    );
  }
}

class _ReturnSheet extends StatefulWidget {
  final String batchId;
  final GradeService service;
  const _ReturnSheet({required this.batchId, required this.service});
  @override
  State<_ReturnSheet> createState() => _ReturnSheetState();
}

class _ReturnSheetState extends State<_ReturnSheet> {
  final noteController = TextEditingController();
  bool sending = false;
  String? error;

  @override
  void dispose() { noteController.dispose(); super.dispose(); }

  Future<void> _send() async {
    final note = noteController.text.trim();
    if (note.isEmpty) return setState(() => error = 'Catatan wajib diisi agar dosen tahu yang perlu diperbaiki.');
    setState(() { sending = true; error = null; });
    try {
      await widget.service.returnBatch(widget.batchId, note);
      if (mounted) Navigator.of(context).pop(true);
    } on DioException catch (e) {
      if (mounted) setState(() { error = ApiClient.mapError(e); sending = false; });
    }
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.gutter),
    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      TextField(
        key: const Key('returnNote'),
        controller: noteController,
        enabled: !sending,
        maxLines: 3,
        maxLength: 1000,
        decoration: InputDecoration(labelText: 'Catatan untuk dosen', errorText: error),
      ),
      PrimaryButton(label: 'Kembalikan ke dosen', icon: Icons.undo_rounded, loading: sending, onPressed: sending ? null : _send),
    ]),
  );
}
