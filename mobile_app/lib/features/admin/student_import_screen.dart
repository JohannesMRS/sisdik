import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import '../../core/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/list_group.dart';
import '../../core/widgets/primary_button.dart';
import '../../core/widgets/secondary_button.dart';
import '../../core/widgets/section_header.dart';
import '../../core/widgets/status_text.dart';
import '../../services/admin_service.dart';
import 'admin_widgets.dart';

/// File CSV terpilih: nama dan isi.
typedef PickedCsv = ({String name, List<int> bytes});

/// Pemilih file CSV bersama (import mahasiswa dan import nilai).
Future<PickedCsv?> pickCsvFile() async {
  final picked = await FilePicker.pickFile(type: FileType.custom, allowedExtensions: ['csv']);
  if (picked == null) return null;
  return (name: picked.name, bytes: await picked.readAsBytes());
}

/// Import mahasiswa CSV: pilih file → pratinjau (error per baris) → simpan semua.
class StudentImportScreen extends StatefulWidget {
  final AdminService? service;
  final Future<PickedCsv?> Function()? pickCsv;
  const StudentImportScreen({super.key, this.service, this.pickCsv});
  @override
  State<StudentImportScreen> createState() => _StudentImportScreenState();
}

class _StudentImportScreenState extends State<StudentImportScreen> {
  late final service = widget.service ?? AdminService();
  PickedCsv? file;
  String? programId;
  List<dynamic> programs = [];
  bool isDepartment = true;
  bool started = false;
  bool busy = false;
  Map<String, dynamic>? preview;
  List<dynamic> rowErrors = [];
  String? error;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!started) {
      started = true;
      isDepartment = AdminScopeInfo.of(context).isDepartment;
      if (isDepartment) {
        service.getStudyPrograms().then((value) { if (mounted) setState(() => programs = value); }).catchError((_) {});
      }
    }
  }

  Future<void> _choose() async {
    final picked = await (widget.pickCsv ?? pickCsvFile)();
    if (picked == null) return;
    setState(() { file = picked; preview = null; rowErrors = []; error = null; });
    await _send(dryRun: true);
  }

  Future<void> _send({required bool dryRun}) async {
    if (file == null) return;
    if (isDepartment && programId == null) {
      setState(() => error = 'Pilih program studi terlebih dahulu.');
      return;
    }
    setState(() { busy = true; error = null; });
    try {
      final result = await service.importStudents(bytes: file!.bytes, filename: file!.name, studyProgramId: programId, dryRun: dryRun);
      if (dryRun) {
        setState(() { preview = result; rowErrors = []; });
      } else if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('${result['created']} mahasiswa berhasil diimpor.')));
        Navigator.of(context).maybePop();
      }
    } on DioException catch (e) {
      final body = e.response?.data;
      final details = body is Map && body['error']?['code'] == 'IMPORT_INVALID' ? body['error']['details'] : null;
      setState(() {
        preview = null;
        rowErrors = details is List ? details : [];
        error = ApiClient.mapError(e);
      });
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final canSave = preview != null && rowErrors.isEmpty && !busy;
    return Scaffold(
      appBar: AppBar(title: const Text('Import Mahasiswa')),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.gutter),
        children: [
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Format CSV', style: AppText.bodyMedium),
                const SizedBox(height: AppSpacing.s4),
                Text('nim,nama,angkatan,rombel,email', style: AppText.dataCaption),
                const SizedBox(height: AppSpacing.s4),
                Text('Contoh: 2505101001,Ahmad Fauzi,2025,A,ahmad@mail.com. Email opsional; jangan pakai tanda kutip. Password awal = NIM.', style: AppText.caption),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.s16),
          if (isDepartment) ...[
            DropdownButtonFormField<String>(
              style: AppText.body,
              initialValue: programId,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Program studi'),
              items: [for (final program in programs) DropdownMenuItem(value: program['id'].toString(), child: Text(program['name'].toString()))],
              onChanged: (value) => setState(() { programId = value; preview = null; rowErrors = []; }),
            ),
            const SizedBox(height: AppSpacing.s16),
          ],
          SecondaryButton(label: file == null ? 'Pilih file CSV' : 'Ganti file (${file!.name})', icon: Icons.upload_file_rounded, onPressed: busy ? null : _choose),
          const SizedBox(height: AppSpacing.s16),
          if (busy) const LinearProgressIndicator(),
          if (error != null) StatusText(text: error!, icon: Icons.error_outline_rounded, color: AppColors.danger),
          if (rowErrors.isNotEmpty) ...[
            SectionHeader(title: 'Kesalahan (${rowErrors.length})'),
            ListGroup(
              children: [
                for (final item in rowErrors)
                  ListRow(
                    title: Text('Baris ${item['line']} · ${item['field']}', style: AppText.dataCaption),
                    subtitle: Text(item['message']?.toString() ?? '-'),
                  ),
              ],
            ),
          ],
          if (preview != null) ...[
            SectionHeader(title: 'Pratinjau'),
            Text('${preview!['total']} mahasiswa siap diimpor.', style: AppText.body),
            if ((preview!['classGroupsCreated'] as List? ?? const []).isNotEmpty)
              Text('Rombel baru: ${(preview!['classGroupsCreated'] as List).join(', ')}', style: AppText.caption),
          ],
          const SizedBox(height: AppSpacing.s20),
          PrimaryButton(
            key: const Key('importSaveButton'),
            label: preview == null ? 'Simpan' : 'Simpan ${preview!['total']} mahasiswa',
            loading: busy,
            onPressed: canSave ? () => _send(dryRun: false) : null,
          ),
        ],
      ),
    );
  }
}
