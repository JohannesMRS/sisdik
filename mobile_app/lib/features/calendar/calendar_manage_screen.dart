import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import '../../core/api_client.dart';
import '../../core/formatters.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_bottom_sheet.dart';
import '../../core/widgets/confirm_dialog.dart';
import '../../core/widgets/error_state.dart';
import '../../core/widgets/list_group.dart';
import '../../core/widgets/primary_button.dart';
import '../../core/widgets/section_header.dart';
import '../../core/widgets/skeleton_box.dart';
import '../../services/admin_service.dart';
import '../../services/calendar_service.dart';
import 'calendar_screen.dart';

/// Kelola kalender akademik (admin jurusan): pilih periode, tambah/ubah/hapus agenda.
class CalendarManageScreen extends StatefulWidget {
  final CalendarService? service;
  final AdminService? adminService;
  const CalendarManageScreen({super.key, this.service, this.adminService});
  @override
  State<CalendarManageScreen> createState() => _CalendarManageScreenState();
}

class _CalendarManageScreenState extends State<CalendarManageScreen> {
  late final service = widget.service ?? CalendarService();
  late final adminService = widget.adminService ?? AdminService();
  bool loading = true;
  String? error;
  List<dynamic> periods = [];
  String? periodId;
  List<dynamic> events = [];

  @override
  void initState() { super.initState(); _init(); }

  Future<void> _init() async {
    try {
      periods = await adminService.getPeriods();
      final active = periods.where((p) => p['isActive'] == true);
      periodId = (active.isNotEmpty ? active.first : periods.firstOrNull)?['id']?.toString();
      await _load();
    } on DioException catch (e) {
      if (mounted) setState(() { error = ApiClient.mapError(e); loading = false; });
    }
  }

  Future<void> _load() async {
    setState(() { loading = true; error = null; });
    try { events = periodId == null ? [] : await service.list(periodId: periodId); }
    on DioException catch (e) { error = ApiClient.mapError(e); }
    finally { if (mounted) setState(() => loading = false); }
  }

  Future<void> _edit([Map<String, dynamic>? event]) async {
    if (periodId == null) return;
    final saved = await AppBottomSheet.show<Map<String, dynamic>>(
      context,
      title: event == null ? 'Tambah agenda' : 'Ubah agenda',
      child: _EventForm(service: service, periodId: periodId!, initial: event),
    );
    if (saved != null && mounted) await _load();
  }

  Future<void> _delete(Map<String, dynamic> event) async {
    final confirmed = await ConfirmDialog.show(
      context, title: 'Hapus agenda', content: event['title']?.toString() ?? '', actionLabel: 'Hapus', destructive: true,
    );
    if (!confirmed) return;
    try {
      await service.delete(event['id'].toString());
      await _load();
    } on DioException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(ApiClient.mapError(e))));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Kalender Akademik')),
    floatingActionButton: FloatingActionButton(tooltip: 'Tambah agenda', onPressed: () => _edit(), child: const Icon(Icons.add_rounded)),
    body: error != null
        ? ErrorState(message: error!, onRetry: _init)
        : ListView(
            padding: const EdgeInsets.fromLTRB(AppSpacing.gutter, AppSpacing.s8, AppSpacing.gutter, 96),
            children: [
              DropdownButtonFormField<String>(
                initialValue: periodId,
                decoration: const InputDecoration(labelText: 'Periode'),
                items: [for (final p in periods) DropdownMenuItem(value: p['id'].toString(), child: Text(p['label']?.toString() ?? '-'))],
                onChanged: (value) { setState(() => periodId = value); _load(); },
              ),
              const SizedBox(height: AppSpacing.section),
              if (loading)
                const SkeletonCard()
              else if (events.isEmpty)
                Text('Belum ada agenda pada periode ini.', style: AppText.body.copyWith(color: AppColors.inkMuted))
              else
                for (final entry in groupEventsByMonth(events).entries) ...[
                  SectionHeader(title: entry.key),
                  ListGroup(children: [
                    for (final item in entry.value)
                      eventRow(item, onTap: () => _edit(item), trailing: IconButton(
                        tooltip: 'Hapus agenda',
                        icon: const Icon(Icons.delete_outline_rounded, color: AppColors.danger),
                        onPressed: () => _delete(item),
                      )),
                  ]),
                  const SizedBox(height: AppSpacing.section),
                ],
            ],
          ),
  );
}

/// Form agenda (pemilik controller sendiri). Tanggal diketik YYYY-MM-DD atau dipilih lewat ikon.
class _EventForm extends StatefulWidget {
  final CalendarService service;
  final String periodId;
  final Map<String, dynamic>? initial;
  const _EventForm({required this.service, required this.periodId, this.initial});
  @override
  State<_EventForm> createState() => _EventFormState();
}

class _EventFormState extends State<_EventForm> {
  final formKey = GlobalKey<FormState>();
  late final title = TextEditingController(text: widget.initial?['title']?.toString() ?? '');
  late final start = TextEditingController(text: widget.initial?['startsOn']?.toString() ?? '');
  late final end = TextEditingController(text: widget.initial?['endsOn']?.toString() ?? '');
  late final description = TextEditingController(text: widget.initial?['description']?.toString() ?? '');
  late String kind = widget.initial?['kind']?.toString() ?? 'lainnya';
  String? serverError;
  bool saving = false;

  static final _date = RegExp(r'^\d{4}-\d{2}-\d{2}$');

  @override
  void dispose() { title.dispose(); start.dispose(); end.dispose(); description.dispose(); super.dispose(); }

  String? _validateDate(String? value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return 'Wajib diisi.';
    if (!_date.hasMatch(text) || DateTime.tryParse(text) == null) return 'Tulis YYYY-MM-DD.';
    return null;
  }

  String? _validateEnd(String? value) {
    final base = _validateDate(value);
    if (base != null) return base;
    if (_validateDate(start.text) == null && value!.trim().compareTo(start.text.trim()) < 0) {
      return 'Tanggal selesai tidak boleh sebelum tanggal mulai.';
    }
    return null;
  }

  Future<void> _pick(TextEditingController controller) async {
    final current = DateTime.tryParse(controller.text) ?? DateTime.now();
    final picked = await showDatePicker(context: context, firstDate: DateTime(2000), lastDate: DateTime(2100), initialDate: current);
    if (picked != null) {
      controller.text = '${picked.year}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}';
    }
  }

  Future<void> _save() async {
    if (!formKey.currentState!.validate()) return;
    setState(() { saving = true; serverError = null; });
    final body = {
      'periodId': widget.periodId,
      'title': title.text.trim(),
      'kind': kind,
      'startsOn': start.text.trim(),
      'endsOn': end.text.trim(),
      'description': description.text.trim().isEmpty ? null : description.text.trim(),
    };
    try {
      final id = widget.initial?['id']?.toString();
      final saved = id == null ? await widget.service.create(body) : await widget.service.update(id, body);
      if (mounted) Navigator.of(context).pop(saved);
    } on DioException catch (e) {
      if (mounted) setState(() { serverError = ApiClient.mapError(e); saving = false; });
    }
  }

  Widget _dateField(Key key, String label, TextEditingController controller, FormFieldValidator<String> validator) => TextFormField(
    key: key,
    controller: controller,
    keyboardType: TextInputType.datetime,
    validator: validator,
    decoration: InputDecoration(
      labelText: label,
      hintText: 'YYYY-MM-DD',
      suffixIcon: IconButton(tooltip: 'Pilih tanggal', icon: const Icon(Icons.event_outlined), onPressed: () => _pick(controller)),
    ),
  );

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.gutter),
    child: Form(
      key: formKey,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextFormField(
            key: const Key('eventTitle'),
            controller: title,
            maxLength: 150,
            decoration: const InputDecoration(labelText: 'Judul'),
            validator: (value) => value == null || value.trim().isEmpty ? 'Judul wajib diisi.' : null,
          ),
          DropdownButtonFormField<String>(
            initialValue: kind,
            decoration: const InputDecoration(labelText: 'Jenis'),
            items: [for (final entry in eventKindLabels.entries) DropdownMenuItem(value: entry.key, child: Text(entry.value))],
            onChanged: (value) => setState(() => kind = value ?? kind),
          ),
          const SizedBox(height: AppSpacing.s12),
          Row(children: [
            Expanded(child: _dateField(const Key('eventStart'), 'Mulai', start, _validateDate)),
            const SizedBox(width: AppSpacing.s12),
            Expanded(child: _dateField(const Key('eventEnd'), 'Selesai', end, _validateEnd)),
          ]),
          const SizedBox(height: AppSpacing.s12),
          TextFormField(controller: description, maxLength: 1000, decoration: const InputDecoration(labelText: 'Keterangan (opsional)')),
          if (serverError != null) ...[
            Text(serverError!, style: AppText.body.copyWith(color: AppColors.danger)),
            const SizedBox(height: AppSpacing.s12),
          ],
          PrimaryButton(key: const Key('eventSave'), label: 'Simpan', onPressed: saving ? null : _save),
        ],
      ),
    ),
  );
}
