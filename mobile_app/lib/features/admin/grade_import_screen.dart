import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import '../../core/api_client.dart';
import '../../core/formatters.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/list_group.dart';
import '../../core/widgets/primary_button.dart';
import '../../core/widgets/secondary_button.dart';
import '../../core/widgets/section_header.dart';
import '../../core/widgets/status_text.dart';
import '../../services/admin_service.dart';
import 'student_import_screen.dart' show PickedCsv, pickCsvFile;

const _statusLabels = {'submitted': 'Menunggu pengesahan', 'approved': 'Disahkan', 'returned': 'Dikembalikan', 'draft': 'Draft'};

/// Import riwayat nilai lama (ekspor SIAKAD): pilih CSV → pratinjau / error per baris → kirim ke Kaprodi.
class GradeImportScreen extends StatefulWidget {
  final AdminService? service;
  final Future<PickedCsv?> Function()? pickCsv;
  const GradeImportScreen({super.key, this.service, this.pickCsv});
  @override
  State<GradeImportScreen> createState() => _GradeImportScreenState();
}

class _GradeImportScreenState extends State<GradeImportScreen> {
  late final service = widget.service ?? AdminService();
  PickedCsv? file;
  Map<String, dynamic>? preview;
  List<dynamic> rowErrors = [];
  List<dynamic> imports = [];
  bool busy = false;
  String? error;
  String? done;

  @override
  void initState() { super.initState(); _loadImports(); }

  Future<void> _loadImports() async {
    try {
      final result = await service.listGradeImports();
      if (mounted) setState(() => imports = result);
    } catch (_) {
      // Daftar riwayat import bersifat pelengkap.
    }
  }

  Future<void> _choose() async {
    final picked = await (widget.pickCsv ?? pickCsvFile)();
    if (picked == null) return;
    setState(() { file = picked; preview = null; rowErrors = []; error = null; done = null; });
    await _send(dryRun: true);
  }

  Future<void> _send({required bool dryRun}) async {
    if (file == null) return;
    setState(() { busy = true; error = null; });
    try {
      final result = await service.importGrades(bytes: file!.bytes, filename: file!.name, dryRun: dryRun);
      if (dryRun) {
        setState(() => preview = result);
      } else {
        setState(() { done = '${result['rows']} nilai dikirim. Menunggu pengesahan Kaprodi.'; file = null; preview = null; });
        await _loadImports();
      }
    } on DioException catch (e) {
      final body = e.response?.data;
      final details = body is Map && body['error'] is Map ? body['error']['details'] : null;
      setState(() {
        rowErrors = details is List ? details : [];
        error = rowErrors.isEmpty ? ApiClient.mapError(e) : null;
        preview = null;
      });
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _delete(Map<String, dynamic> item) async {
    try {
      await service.deleteGradeImport(item['id'].toString());
      await _loadImports();
    } on DioException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(ApiClient.mapError(e))));
    }
  }

  @override
  Widget build(BuildContext context) {
    final rows = List<dynamic>.from(preview?['preview'] as List? ?? []);
    return Scaffold(
      appBar: AppBar(title: const Text('Import Nilai Lama')),
      body: ListView(padding: const EdgeInsets.fromLTRB(AppSpacing.gutter, AppSpacing.s8, AppSpacing.gutter, AppSpacing.s32), children: [
        AppCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Format CSV', style: AppText.heading),
          const SizedBox(height: AppSpacing.s8),
          Text('nim,kode_mk,tahun_akademik,periode,nilai_angka,nilai_huruf', style: AppText.dataCaption),
          const SizedBox(height: AppSpacing.s8),
          Text('Contoh: 2405101001,TRPL101,2024/2025,ganjil,85,\n'
            'Isi nilai angka (titik untuk desimal) atau huruf. Periode lama harus sudah dibuat Admin Jurusan dan MK sudah ada di katalog.',
            style: AppText.caption.copyWith(color: AppColors.inkMuted)),
        ])),
        const SizedBox(height: AppSpacing.s16),
        SecondaryButton(label: 'Pilih file CSV', icon: Icons.upload_file_rounded, onPressed: busy ? null : _choose),
        if (file != null) ...[
          const SizedBox(height: AppSpacing.s8),
          Text(file!.name, style: AppText.dataCaption),
        ],
        if (done != null) ...[
          const SizedBox(height: AppSpacing.s16),
          StatusText(text: done!, icon: Icons.check_circle_rounded, color: AppColors.success),
        ],
        if (error != null) ...[
          const SizedBox(height: AppSpacing.s16),
          StatusText(text: error!, icon: Icons.error_outline_rounded, color: AppColors.danger),
        ],
        if (rowErrors.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.s16),
          SectionHeader(title: '${rowErrors.length} kesalahan'),
          ListGroup(children: [
            for (final item in rowErrors)
              ListRow(title: Text('Baris ${item['line']} · ${item['field']}: ${item['message']}', style: AppText.body.copyWith(color: AppColors.danger))),
          ]),
        ],
        if (rows.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.s16),
          SectionHeader(title: 'Pratinjau (${preview?['rows']} nilai)'),
          ListGroup(children: [
            for (final item in rows)
              ListRow(
                title: Text('${item['name']} · ${item['courseCode']}'),
                subtitle: Text('${item['nim']} · ${item['period']}', style: AppText.dataCaption),
                trailing: Text('${item['letter']}${item['score'] == null ? '' : ' · ${formatScore(item['score'])}'}', style: AppText.bodyMedium),
              ),
          ]),
        ],
        const SizedBox(height: AppSpacing.s16),
        PrimaryButton(
          key: const Key('gradeImportSubmit'),
          label: 'Kirim ke Kaprodi',
          icon: Icons.send_rounded,
          loading: busy,
          onPressed: busy || rows.isEmpty || rowErrors.isNotEmpty ? null : () => _send(dryRun: false),
        ),
        if (imports.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.section),
          const SectionHeader(title: 'Riwayat import'),
          ListGroup(children: [
            for (final raw in imports)
              Builder(builder: (_) {
                final item = Map<String, dynamic>.from(raw as Map);
                return ListRow(
                  title: Text('${item['rows']} nilai · ${_statusLabels[item['status']] ?? item['status']}'),
                  subtitle: Text([
                    formatDateTime(parseDeadline(item['createdAt'])),
                    if (item['reviewNote'] != null) 'Catatan: ${item['reviewNote']}',
                  ].join(' · '), style: AppText.caption.copyWith(color: AppColors.inkMuted)),
                  trailing: item['status'] == 'approved'
                    ? null
                    : IconButton(tooltip: 'Hapus', icon: const Icon(Icons.delete_outline_rounded), onPressed: () => _delete(item)),
                );
              }),
          ]),
        ],
      ]),
    );
  }
}
