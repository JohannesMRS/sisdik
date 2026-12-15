import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import '../../core/api_client.dart';
import '../../core/formatters.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_bottom_sheet.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/error_state.dart';
import '../../core/widgets/list_group.dart';
import '../../core/widgets/primary_button.dart';
import '../../core/widgets/secondary_button.dart';
import '../../core/widgets/skeleton_box.dart';
import '../../core/widgets/status_text.dart';
import '../../services/grade_service.dart';

/// Nilai akhir satu kelas: draft oleh pengampu, kunci & ajukan oleh koordinator, revisi setelah disahkan.
class FinalGradesScreen extends StatefulWidget {
  final String classId;
  final GradeService? service;
  const FinalGradesScreen({super.key, required this.classId, this.service});
  @override
  State<FinalGradesScreen> createState() => _FinalGradesScreenState();
}

class _FinalGradesScreenState extends State<FinalGradesScreen> {
  late final service = widget.service ?? GradeService();
  final controllers = <String, TextEditingController>{};
  Map<String, dynamic>? data;
  bool loading = true;
  bool saving = false;
  String? error;

  @override
  void initState() { super.initState(); _load(); }

  @override
  void dispose() {
    for (final controller in controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    setState(() { loading = true; error = null; });
    try {
      final result = await service.getFinalGrades(widget.classId);
      for (final item in result['students'] as List) {
        final student = Map<String, dynamic>.from(item as Map);
        final text = student['score'] == null ? '' : formatScore(student['score']);
        (controllers[student['studentId'].toString()] ??= TextEditingController()).text = text;
      }
      data = result;
    } on DioException catch (e) {
      error = ApiClient.mapError(e);
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  String get _status => (data?['batch'] as Map?)?['status']?.toString() ?? 'draft';
  bool get _editable => _status == 'draft' || _status == 'returned';
  List<Map<String, dynamic>> get _students =>
    List<Map<String, dynamic>>.from((data?['students'] as List? ?? []).map((e) => Map<String, dynamic>.from(e as Map)));

  void _snack(String message) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));

  /// Simpan hanya baris yang berubah; berhenti di kesalahan pertama.
  Future<bool> _saveChanged() async {
    final changes = <String, double>{};
    for (final student in _students) {
      final id = student['studentId'].toString();
      final text = controllers[id]!.text.trim();
      if (text.isEmpty) continue;
      final value = parseScore(text);
      if (value == null) {
        _snack('Nilai ${student['name']} harus 0–100 dengan maksimal satu desimal.');
        return false;
      }
      final original = (student['score'] as num?)?.toDouble();
      if (original != value) changes[id] = value;
    }
    if (changes.isEmpty) return true;
    setState(() => saving = true);
    try {
      for (final entry in changes.entries) {
        await service.saveFinalGrade(widget.classId, entry.key, entry.value);
      }
      if (mounted) _snack('${changes.length} nilai disimpan.');
      await _load();
      return true;
    } on DioException catch (e) {
      if (mounted) _snack(ApiClient.mapError(e));
      return false;
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  Future<void> _submit() async {
    final ok = await showDialog<bool>(context: context, builder: (context) => AlertDialog(
      title: const Text('Kunci & ajukan nilai?'),
      content: const Text('Nilai tidak bisa diubah lagi sampai Kaprodi mengesahkan atau mengembalikannya.'),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Batal')),
        TextButton(onPressed: () => Navigator.of(context).pop(true), child: const Text('Ajukan')),
      ],
    ));
    if (ok != true || !await _saveChanged()) return;
    try {
      await service.submitFinalGrades(widget.classId);
      await _load();
    } on DioException catch (e) {
      if (mounted) _snack(ApiClient.mapError(e));
    }
  }

  Future<void> _revise(Map<String, dynamic> student) async {
    final sent = await AppBottomSheet.show<bool>(context, title: 'Revisi nilai ${student['name']}',
      child: _RevisionSheet(classId: widget.classId, student: student, service: service));
    if (sent == true && mounted) {
      _snack('Revisi dikirim ke Kaprodi.');
      await _load();
    }
  }

  String _reference(Map<String, dynamic> student) {
    final assignment = student['assignmentAverage'] == null ? '-' : formatScore(student['assignmentAverage']);
    final attendance = student['attendancePercent'] == null ? '-' : '${student['attendancePercent']}%';
    return 'Tugas $assignment · Hadir $attendance';
  }

  Widget _trailing(Map<String, dynamic> student) {
    final id = student['studentId'].toString();
    if (_editable) {
      return SizedBox(width: 132, child: Row(children: [
        Expanded(child: TextField(
          key: Key('score-$id'),
          controller: controllers[id],
          enabled: !saving,
          textAlign: TextAlign.center,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(hintText: '0–100', isDense: true),
          onChanged: (_) => setState(() {}),
        )),
        const SizedBox(width: AppSpacing.s12),
        SizedBox(width: 24, child: Builder(builder: (_) {
          final value = parseScore(controllers[id]!.text);
          return Text(value == null ? '-' : gradeLetter(value), key: Key('letter-$id'), style: AppText.heading);
        })),
      ]));
    }
    final revision = student['revision'] as Map?;
    return Column(crossAxisAlignment: CrossAxisAlignment.end, mainAxisSize: MainAxisSize.min, children: [
      Text('${student['letter'] ?? '-'} · ${formatScore(student['score'])}', style: AppText.bodyMedium),
      if (_status == 'approved')
        revision?['status'] == 'pending'
          ? Text('Revisi menunggu', style: AppText.caption.copyWith(color: AppColors.amber))
          : TextButton(key: Key('revise-$id'), onPressed: () => _revise(student), child: const Text('Ajukan revisi')),
    ]);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Nilai Akhir')),
    body: loading
      ? const Padding(padding: EdgeInsets.all(AppSpacing.gutter), child: SkeletonCard())
      : error != null
        ? ErrorState(message: error!, onRetry: _load)
        : RefreshIndicator(onRefresh: _load, child: _body()),
  );

  Widget _body() {
    final batch = data?['batch'] as Map?;
    final students = _students;
    return ListView(padding: const EdgeInsets.fromLTRB(AppSpacing.gutter, AppSpacing.s8, AppSpacing.gutter, AppSpacing.s32), children: [
      AppCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        StatusText(
          text: gradeBatchStatusLabels[_status] ?? _status,
          icon: _status == 'approved' ? Icons.verified_rounded : Icons.edit_note_rounded,
          color: _status == 'approved' ? AppColors.success : _status == 'returned' ? AppColors.danger : AppColors.navy,
        ),
        if (batch?['reviewNote'] != null && _status == 'returned') ...[
          const SizedBox(height: AppSpacing.s8),
          Text(batch!['reviewNote'].toString(), style: AppText.body),
        ],
        const SizedBox(height: AppSpacing.s8),
        Text('A ≥ 81 · B ≥ 71 · C ≥ 61 · D ≥ 41 · E < 41', style: AppText.caption.copyWith(color: AppColors.inkMuted)),
      ])),
      const SizedBox(height: AppSpacing.s16),
      ListGroup(children: [
        for (final student in students)
          ListRow(
            title: Text(student['name']?.toString() ?? ''),
            subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${student['nim'] ?? ''}${student['removed'] == true ? ' · dikeluarkan' : ''}', style: AppText.dataCaption),
              Text(_reference(student), style: AppText.caption.copyWith(color: AppColors.inkMuted)),
            ]),
            trailing: _trailing(student),
          ),
      ]),
      if (_editable) ...[
        const SizedBox(height: AppSpacing.s24),
        SecondaryButton(label: 'Simpan nilai', icon: Icons.save_outlined, onPressed: saving ? null : _saveChanged),
        if (data?['isCoordinator'] == true) ...[
          const SizedBox(height: AppSpacing.s12),
          PrimaryButton(label: 'Kunci & ajukan', icon: Icons.lock_outline_rounded, loading: saving, onPressed: saving ? null : _submit),
        ],
      ],
    ]);
  }
}

/// Sheet revisi; controller dimiliki widget ini agar dibuang setelah sheet benar-benar tertutup.
class _RevisionSheet extends StatefulWidget {
  final String classId;
  final Map<String, dynamic> student;
  final GradeService service;
  const _RevisionSheet({required this.classId, required this.student, required this.service});
  @override
  State<_RevisionSheet> createState() => _RevisionSheetState();
}

class _RevisionSheetState extends State<_RevisionSheet> {
  final scoreController = TextEditingController();
  final reasonController = TextEditingController();
  bool sending = false;
  String? error;

  @override
  void dispose() { scoreController.dispose(); reasonController.dispose(); super.dispose(); }

  Future<void> _send() async {
    final score = parseScore(scoreController.text);
    final reason = reasonController.text.trim();
    if (score == null) return setState(() => error = 'Nilai 0–100, maksimal satu desimal.');
    if (reason.isEmpty) return setState(() => error = 'Alasan revisi wajib diisi.');
    setState(() { sending = true; error = null; });
    try {
      await widget.service.requestRevision(widget.classId, widget.student['studentId'].toString(), score, reason);
      if (mounted) Navigator.of(context).pop(true);
    } on DioException catch (e) {
      if (mounted) setState(() { error = ApiClient.mapError(e); sending = false; });
    }
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.gutter),
    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text('Nilai sekarang: ${widget.student['letter'] ?? '-'} · ${formatScore(widget.student['score'])}', style: AppText.body),
      const SizedBox(height: AppSpacing.s12),
      TextField(
        key: const Key('revisionScore'),
        controller: scoreController,
        enabled: !sending,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: const InputDecoration(labelText: 'Nilai baru'),
      ),
      const SizedBox(height: AppSpacing.s12),
      TextField(
        key: const Key('revisionReason'),
        controller: reasonController,
        enabled: !sending,
        maxLines: 3,
        maxLength: 1000,
        decoration: InputDecoration(labelText: 'Alasan revisi', errorText: error),
      ),
      PrimaryButton(label: 'Kirim revisi', icon: Icons.send_rounded, loading: sending, onPressed: sending ? null : _send),
    ]),
  );
}
