import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import '../../core/api_client.dart';
import '../../core/formatters.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_bottom_sheet.dart';
import '../../core/widgets/confirm_dialog.dart';
import '../../core/widgets/list_group.dart';
import '../../core/widgets/primary_button.dart';
import '../../core/widgets/section_header.dart';
import '../../services/schedule_service.dart';

/// Bagian "Jadwal" di detail kelas admin: daftar slot, tambah/ubah/hapus. Bentrok ditolak server (409).
class ClassScheduleSection extends StatefulWidget {
  final String classId;
  final ScheduleService? service;
  const ClassScheduleSection({super.key, required this.classId, this.service});
  @override
  State<ClassScheduleSection> createState() => _ClassScheduleSectionState();
}

class _ClassScheduleSectionState extends State<ClassScheduleSection> {
  late final service = widget.service ?? ScheduleService();
  List<dynamic>? slots;
  String? error;

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    try {
      final loaded = await service.list(widget.classId);
      if (mounted) setState(() { slots = loaded; error = null; });
    } on DioException catch (e) {
      if (mounted) setState(() => error = ApiClient.mapError(e));
    }
  }

  Future<void> _edit([Map<String, dynamic>? slot]) async {
    final updated = await AppBottomSheet.show<List<dynamic>>(
      context,
      title: slot == null ? 'Tambah jadwal' : 'Ubah jadwal',
      child: _ScheduleForm(classId: widget.classId, service: service, initial: slot),
    );
    if (updated != null && mounted) setState(() => slots = updated);
  }

  Future<void> _delete(Map<String, dynamic> slot) async {
    final confirmed = await ConfirmDialog.show(
      context, title: 'Hapus jadwal', content: formatSchedule(slot), actionLabel: 'Hapus', destructive: true,
    );
    if (!confirmed) return;
    try {
      final updated = await service.delete(widget.classId, slot['id'].toString());
      if (mounted) setState(() => slots = updated);
    } on DioException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(ApiClient.mapError(e))));
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      SectionHeader(title: 'Jadwal', actionLabel: 'Tambah', onAction: () => _edit()),
      if (error != null)
        Text(error!, style: AppText.caption.copyWith(color: AppColors.danger))
      else if (slots == null)
        Text('Memuat jadwal…', style: AppText.caption)
      else if (slots!.isEmpty)
        Text('Belum ada jadwal.', style: AppText.caption)
      else
        ListGroup(children: [
          for (final raw in slots!)
            Builder(builder: (_) {
              final slot = Map<String, dynamic>.from(raw as Map);
              return ListRow(
                onTap: () => _edit(slot),
                leading: const Icon(Icons.schedule_rounded, color: AppColors.inkMuted),
                title: Text(formatSchedule(slot)),
                trailing: IconButton(
                  tooltip: 'Hapus jadwal',
                  icon: const Icon(Icons.delete_outline_rounded, color: AppColors.danger),
                  onPressed: () => _delete(slot),
                ),
              );
            }),
        ]),
    ],
  );
}

/// Form slot (pemilik controller sendiri). Jam diketik HH:MM atau dipilih lewat ikon jam.
class _ScheduleForm extends StatefulWidget {
  final String classId;
  final ScheduleService service;
  final Map<String, dynamic>? initial;
  const _ScheduleForm({required this.classId, required this.service, this.initial});
  @override
  State<_ScheduleForm> createState() => _ScheduleFormState();
}

class _ScheduleFormState extends State<_ScheduleForm> {
  final formKey = GlobalKey<FormState>();
  late int day = (widget.initial?['dayOfWeek'] as num?)?.toInt() ?? 1;
  late final start = TextEditingController(text: widget.initial?['startTime']?.toString() ?? '');
  late final end = TextEditingController(text: widget.initial?['endTime']?.toString() ?? '');
  late final room = TextEditingController(text: widget.initial?['room']?.toString() ?? '');
  String? serverError;
  bool saving = false;

  static final _time = RegExp(r'^([01]\d|2[0-3]):[0-5]\d$');

  @override
  void dispose() { start.dispose(); end.dispose(); room.dispose(); super.dispose(); }

  String? _validateTime(String? value) {
    if (value == null || value.trim().isEmpty) return 'Wajib diisi.';
    if (!_time.hasMatch(value.trim())) return 'Tulis HH:MM, mis. 08:00.';
    return null;
  }

  String? _validateEnd(String? value) {
    final base = _validateTime(value);
    if (base != null) return base;
    if (_time.hasMatch(start.text.trim()) && value!.trim().compareTo(start.text.trim()) <= 0) {
      return 'Jam selesai harus setelah jam mulai.';
    }
    return null;
  }

  Future<void> _pick(TextEditingController controller) async {
    final parts = controller.text.split(':');
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: int.tryParse(parts.first) ?? 8, minute: parts.length > 1 ? int.tryParse(parts[1]) ?? 0 : 0),
      builder: (context, child) => MediaQuery(data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true), child: child!),
    );
    if (picked != null) {
      controller.text = '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}';
    }
  }

  Future<void> _save() async {
    if (!formKey.currentState!.validate()) return;
    setState(() { saving = true; serverError = null; });
    final slot = {
      'dayOfWeek': day,
      'startTime': start.text.trim(),
      'endTime': end.text.trim(),
      'room': room.text.trim().replaceAll(RegExp(r'\s+'), ' ').toUpperCase(),
    };
    try {
      final id = widget.initial?['id']?.toString();
      final updated = id == null
          ? await widget.service.create(widget.classId, slot)
          : await widget.service.update(widget.classId, id, slot);
      if (mounted) Navigator.of(context).pop(updated);
    } on DioException catch (e) {
      if (mounted) setState(() { serverError = ApiClient.mapError(e); saving = false; });
    }
  }

  Widget _timeField(Key key, String label, TextEditingController controller, FormFieldValidator<String> validator) => TextFormField(
    key: key,
    controller: controller,
    keyboardType: TextInputType.datetime,
    validator: validator,
    decoration: InputDecoration(
      labelText: label,
      hintText: 'HH:MM',
      suffixIcon: IconButton(tooltip: 'Pilih jam', icon: const Icon(Icons.access_time_rounded), onPressed: () => _pick(controller)),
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
          DropdownButtonFormField<int>(
            initialValue: day,
            decoration: const InputDecoration(labelText: 'Hari'),
            items: [for (var d = 1; d <= 6; d++) DropdownMenuItem(value: d, child: Text(dayName(d)))],
            onChanged: (value) => setState(() => day = value ?? day),
          ),
          const SizedBox(height: AppSpacing.s12),
          Row(children: [
            Expanded(child: _timeField(const Key('scheduleStart'), 'Jam mulai', start, _validateTime)),
            const SizedBox(width: AppSpacing.s12),
            Expanded(child: _timeField(const Key('scheduleEnd'), 'Jam selesai', end, _validateEnd)),
          ]),
          const SizedBox(height: AppSpacing.s12),
          TextFormField(
            key: const Key('scheduleRoom'),
            controller: room,
            textCapitalization: TextCapitalization.characters,
            maxLength: 30,
            decoration: const InputDecoration(labelText: 'Ruang', hintText: 'mis. A101 atau DARING'),
            validator: (value) => value == null || value.trim().isEmpty ? 'Ruang wajib diisi.' : null,
          ),
          if (serverError != null) ...[
            Text(serverError!, style: AppText.body.copyWith(color: AppColors.danger)),
            const SizedBox(height: AppSpacing.s12),
          ],
          PrimaryButton(key: const Key('scheduleSave'), label: 'Simpan', onPressed: saving ? null : _save),
        ],
      ),
    ),
  );
}
