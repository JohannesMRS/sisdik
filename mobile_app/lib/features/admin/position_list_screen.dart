import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import '../../core/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_bottom_sheet.dart';
import '../../core/widgets/confirm_dialog.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/error_state.dart';
import '../../core/widgets/list_group.dart';
import '../../core/widgets/primary_button.dart';
import '../../core/widgets/skeleton_box.dart';
import '../../services/admin_service.dart';
import 'admin_widgets.dart';

/// Pesan saat jabatan masih terisi (409 POSITION_OCCUPIED).
const positionOccupiedMessage = 'Jabatan ini masih terisi. Akhiri jabatan sebelumnya terlebih dahulu.';

/// Jabatan dosen aktif (Kajur, Sekjur, Kaprodi, Kalab). Dosen tetap berperan sebagai dosen.
class PositionListScreen extends StatefulWidget {
  final AdminService? service;
  const PositionListScreen({super.key, this.service});
  @override
  State<PositionListScreen> createState() => _PositionListScreenState();
}

class _PositionListScreenState extends State<PositionListScreen> {
  late final service = widget.service ?? AdminService();
  bool loading = true;
  String? error;
  List<dynamic> positions = [];

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    setState(() { loading = true; error = null; });
    try { positions = await service.getPositions(); }
    on DioException catch (e) { error = ApiClient.mapError(e); }
    finally { if (mounted) setState(() => loading = false); }
  }

  Future<void> _end(Map<String, dynamic> position) async {
    final label = positionLabels[position['position']] ?? position['position'];
    final confirmed = await ConfirmDialog.show(
      context,
      title: 'Akhiri jabatan',
      content: 'Akhiri jabatan $label ${position['lecturer']?['name']} per hari ini?',
      actionLabel: 'Akhiri',
      destructive: true,
    );
    if (!confirmed) return;
    try {
      await service.endPosition(position['id'].toString());
      await _load();
    } on DioException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(ApiClient.mapError(e))));
    }
  }

  Future<void> _assign() async {
    final saved = await AppBottomSheet.show<bool>(context, title: 'Tunjuk jabatan', child: _PositionForm(service: service));
    if (saved == true) await _load();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Jabatan Dosen')),
    floatingActionButton: FloatingActionButton.extended(onPressed: _assign, icon: const Icon(Icons.add_rounded), label: const Text('Tunjuk')),
    body: loading
        ? ListView(padding: const EdgeInsets.all(AppSpacing.gutter), children: const [SkeletonCard()])
        : error != null
        ? ErrorState(message: error!, onRetry: _load)
        : positions.isEmpty
        ? const EmptyState(icon: Icons.workspace_premium_rounded, title: 'Belum ada jabatan.', description: 'Tunjuk Kajur, Sekjur, Kaprodi, dan Kalab dari daftar dosen.')
        : RefreshIndicator(
            onRefresh: _load,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(AppSpacing.gutter, AppSpacing.s8, AppSpacing.gutter, 96),
              children: [
                ListGroup(
                  children: [
                    for (final item in positions)
                      Builder(builder: (_) {
                        final position = Map<String, dynamic>.from(item);
                        final scope = position['department']?['name'] ?? position['studyProgram']?['name'] ?? '-';
                        return ListRow(
                          title: Text(positionLabels[position['position']] ?? position['position'].toString()),
                          subtitle: Text('${position['lecturer']?['name'] ?? '-'} · $scope · sejak ${position['startsOn']}'),
                          trailing: IconButton(
                            tooltip: 'Akhiri jabatan',
                            icon: const Icon(Icons.event_busy_outlined, color: AppColors.danger),
                            onPressed: () => _end(position),
                          ),
                        );
                      }),
                  ],
                ),
              ],
            ),
          ),
  );
}

class _PositionForm extends StatefulWidget {
  final AdminService service;
  const _PositionForm({required this.service});
  @override
  State<_PositionForm> createState() => _PositionFormState();
}

class _PositionFormState extends State<_PositionForm> {
  String position = 'kaprodi';
  String? lecturerId;
  String? programId;
  List<dynamic> lecturers = [];
  List<dynamic> programs = [];
  bool saving = false;
  String? serverError;
  Map<String, String?> errors = {};

  bool get needsProgram => position == 'kaprodi' || position == 'kalab';

  @override
  void initState() {
    super.initState();
    Future.wait([widget.service.getLecturers(), widget.service.getStudyPrograms()]).then((values) {
      if (mounted) setState(() { lecturers = values[0]; programs = values[1]; });
    }, onError: (_) {});
  }

  Future<void> _save() async {
    setState(() {
      serverError = null;
      errors = {
        'lecturer': lecturerId == null ? 'Dosen wajib dipilih.' : null,
        'program': needsProgram && programId == null ? 'Program studi wajib dipilih.' : null,
      };
    });
    if (errors.values.any((value) => value != null)) return;
    setState(() => saving = true);
    try {
      await widget.service.assignPosition({'lecturerId': lecturerId, 'position': position, if (needsProgram) 'studyProgramId': programId});
      if (mounted) Navigator.of(context).pop(true);
    } on DioException catch (e) {
      final body = e.response?.data;
      final code = body is Map ? (body['error']?['code']) : null;
      serverError = code == 'POSITION_OCCUPIED' ? positionOccupiedMessage : ApiClient.mapError(e);
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.gutter),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DropdownButtonFormField<String>(
          style: AppText.body,
          initialValue: position,
          decoration: const InputDecoration(labelText: 'Jabatan'),
          items: [for (final entry in positionLabels.entries) DropdownMenuItem(value: entry.key, child: Text(entry.value))],
          onChanged: (value) => setState(() => position = value ?? position),
        ),
        const SizedBox(height: AppSpacing.s12),
        DropdownButtonFormField<String>(
          style: AppText.body,
          initialValue: lecturerId,
          isExpanded: true,
          decoration: InputDecoration(labelText: 'Dosen', errorText: errors['lecturer']),
          items: [
            for (final lecturer in lecturers)
              if (lecturer['isActive'] != false)
                DropdownMenuItem(value: lecturer['id'].toString(), child: Text(lecturer['name'].toString(), overflow: TextOverflow.ellipsis)),
          ],
          onChanged: (value) => setState(() => lecturerId = value),
        ),
        if (needsProgram) ...[
          const SizedBox(height: AppSpacing.s12),
          DropdownButtonFormField<String>(
            style: AppText.body,
            initialValue: programId,
            isExpanded: true,
            decoration: InputDecoration(labelText: 'Program studi', errorText: errors['program']),
            items: [for (final program in programs) DropdownMenuItem(value: program['id'].toString(), child: Text(program['name'].toString()))],
            onChanged: (value) => setState(() => programId = value),
          ),
        ],
        const SizedBox(height: AppSpacing.s16),
        FormErrorText(message: serverError),
        PrimaryButton(label: 'Simpan', loading: saving, onPressed: _save),
      ],
    ),
  );
}
