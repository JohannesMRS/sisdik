import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import '../../core/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_bottom_sheet.dart';
import '../../core/widgets/app_text_field.dart';
import '../../core/widgets/confirm_dialog.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/error_state.dart';
import '../../core/widgets/list_group.dart';
import '../../core/widgets/primary_button.dart';
import '../../core/widgets/skeleton_box.dart';
import '../../core/widgets/status_text.dart';
import '../../services/admin_service.dart';
import 'admin_widgets.dart';

/// Periode akademik (khusus admin jurusan). Periode aktif menentukan semester semua mahasiswa.
class PeriodListScreen extends StatefulWidget {
  final AdminService? service;
  const PeriodListScreen({super.key, this.service});
  @override
  State<PeriodListScreen> createState() => _PeriodListScreenState();
}

class _PeriodListScreenState extends State<PeriodListScreen> {
  late final service = widget.service ?? AdminService();
  bool loading = true;
  String? error;
  List<dynamic> periods = [];

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    setState(() { loading = true; error = null; });
    try { periods = await service.getPeriods(); }
    on DioException catch (e) { error = ApiClient.mapError(e); }
    finally { if (mounted) setState(() => loading = false); }
  }

  Future<void> _run(Future<void> Function() action, String message) async {
    try {
      await action();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
      await _load();
    } on DioException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(ApiClient.mapError(e))));
    }
  }

  Future<void> _activate(Map<String, dynamic> period) async {
    final confirmed = await ConfirmDialog.show(
      context,
      title: 'Aktifkan ${period['label']}',
      content: 'Semester semua mahasiswa akan dihitung ulang dari periode ini.',
      actionLabel: 'Aktifkan',
    );
    if (confirmed) await _run(() => service.activatePeriod(period['id'].toString()), 'Periode diaktifkan.');
  }

  Future<void> _delete(Map<String, dynamic> period) async {
    final confirmed = await ConfirmDialog.show(context, title: 'Hapus periode', content: 'Hapus ${period['label']}?', actionLabel: 'Hapus', destructive: true);
    if (confirmed) await _run(() => service.deletePeriod(period['id'].toString()), 'Periode dihapus.');
  }

  Future<void> _openForm([Map<String, dynamic>? period]) async {
    final saved = await AppBottomSheet.show<bool>(
      context,
      title: period == null ? 'Tambah periode' : 'Edit periode',
      child: _PeriodForm(service: service, period: period),
    );
    if (saved == true) await _load();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Periode Akademik')),
    floatingActionButton: FloatingActionButton.extended(onPressed: _openForm, icon: const Icon(Icons.add_rounded), label: const Text('Tambah')),
    body: loading
        ? ListView(padding: const EdgeInsets.all(AppSpacing.gutter), children: const [SkeletonCard()])
        : error != null
        ? ErrorState(message: error!, onRetry: _load)
        : periods.isEmpty
        ? const EmptyState(icon: Icons.event_note_rounded, title: 'Belum ada periode.', description: 'Tambah periode lalu aktifkan agar semester mahasiswa terhitung.')
        : RefreshIndicator(
            onRefresh: _load,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(AppSpacing.gutter, AppSpacing.s8, AppSpacing.gutter, 96),
              children: [
                ListGroup(
                  children: [
                    for (final item in periods)
                      Builder(builder: (_) {
                        final period = Map<String, dynamic>.from(item);
                        final active = period['isActive'] == true;
                        return ListRow(
                          onTap: () => _openForm(period),
                          title: Text(period['label']?.toString() ?? '-'),
                          subtitle: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('${period['startsOn']} – ${period['endsOn']}', style: AppText.dataCaption),
                              if (active) const StatusText(text: 'Aktif', icon: Icons.check_circle_rounded, color: AppColors.success),
                            ],
                          ),
                          trailing: active
                              ? null
                              : PopupMenuButton<String>(
                                  tooltip: 'Aksi periode',
                                  onSelected: (value) => value == 'activate' ? _activate(period) : _delete(period),
                                  itemBuilder: (_) => const [
                                    PopupMenuItem(value: 'activate', child: Text('Aktifkan')),
                                    PopupMenuItem(value: 'delete', child: Text('Hapus')),
                                  ],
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

class _PeriodForm extends StatefulWidget {
  final AdminService service;
  final Map<String, dynamic>? period;
  const _PeriodForm({required this.service, this.period});
  @override
  State<_PeriodForm> createState() => _PeriodFormState();
}

class _PeriodFormState extends State<_PeriodForm> {
  late final year = TextEditingController(text: widget.period?['startYear']?.toString() ?? '');
  late final startsOn = TextEditingController(text: widget.period?['startsOn']?.toString() ?? '');
  late final endsOn = TextEditingController(text: widget.period?['endsOn']?.toString() ?? '');
  late String term = widget.period?['term']?.toString() ?? 'ganjil';
  bool saving = false;
  String? serverError;
  Map<String, String?> errors = {};

  static final _date = RegExp(r'^\d{4}-\d{2}-\d{2}$');

  @override
  void dispose() { year.dispose(); startsOn.dispose(); endsOn.dispose(); super.dispose(); }

  Future<void> _save() async {
    final startYear = int.tryParse(year.text.trim());
    setState(() {
      serverError = null;
      errors = {
        'year': startYear == null || startYear < 2000 || startYear > 2100 ? 'Isi tahun awal, mis. 2026.' : null,
        'startsOn': _date.hasMatch(startsOn.text.trim()) ? null : 'Format YYYY-MM-DD.',
        'endsOn': _date.hasMatch(endsOn.text.trim()) ? null : 'Format YYYY-MM-DD.',
      };
    });
    if (errors.values.any((value) => value != null)) return;
    final body = {'startYear': startYear, 'term': term, 'startsOn': startsOn.text.trim(), 'endsOn': endsOn.text.trim()};
    setState(() => saving = true);
    try {
      if (widget.period == null) {
        await widget.service.createPeriod(body);
      } else {
        await widget.service.updatePeriod(widget.period!['id'].toString(), body);
      }
      if (mounted) Navigator.of(context).pop(true);
    } on DioException catch (e) {
      serverError = ApiClient.mapError(e);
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
        AppTextField(label: 'Tahun awal', controller: year, errorText: errors['year'], hintText: '2026 = 2026/2027', keyboardType: TextInputType.number, monospace: true),
        const SizedBox(height: AppSpacing.s12),
        SegmentedButton<String>(
          segments: const [ButtonSegment(value: 'ganjil', label: Text('Ganjil')), ButtonSegment(value: 'genap', label: Text('Genap'))],
          selected: {term},
          onSelectionChanged: (value) => setState(() => term = value.first),
        ),
        const SizedBox(height: AppSpacing.s12),
        AppTextField(label: 'Tanggal mulai', controller: startsOn, errorText: errors['startsOn'], hintText: '2026-08-01', monospace: true),
        const SizedBox(height: AppSpacing.s12),
        AppTextField(label: 'Tanggal selesai', controller: endsOn, errorText: errors['endsOn'], hintText: '2027-01-31', monospace: true),
        const SizedBox(height: AppSpacing.s16),
        FormErrorText(message: serverError),
        PrimaryButton(label: 'Simpan', loading: saving, onPressed: _save),
      ],
    ),
  );
}
