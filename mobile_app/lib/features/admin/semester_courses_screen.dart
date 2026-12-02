import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import '../../core/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/error_state.dart';
import '../../core/widgets/primary_button.dart';
import '../../core/widgets/skeleton_box.dart';
import '../../services/admin_service.dart';
import 'admin_widgets.dart';

/// Tahun akademik dimulai Agustus: Desember 2026 → 2026/2027, Maret 2026 → 2025/2026.
int academicStartYear(DateTime now) => now.month >= 8 ? now.year : now.year - 1;

/// Pilihan tahun akademik: tahun berjalan −1, berjalan, +1 (Ganjil & Genap), ditambah nilai tersimpan.
List<String> academicTermChoices(DateTime now, String? saved) {
  final start = academicStartYear(now);
  final choices = <String>{
    for (var year = start - 1; year <= start + 1; year++) ...['$year/${year + 1} Ganjil', '$year/${year + 1} Genap'],
    ?saved,
  }.toList()
    ..sort();
  return choices;
}

/// Semester berjalan: Agustus–Januari Ganjil, Februari–Juli Genap.
String currentAcademicTerm(DateTime now) {
  final start = academicStartYear(now);
  final odd = now.month >= 8 || now.month == 1;
  return '$start/${start + 1} ${odd ? 'Ganjil' : 'Genap'}';
}

/// Atur MK mahasiswa per semester: pilih semester (chip), tahun akademik, lalu centang MK.
class SemesterCoursesScreen extends StatefulWidget {
  final String studentId;
  final int semester;
  final AdminService? service;
  // Tanggal acuan pilihan tahun akademik; dapat diganti saat pengujian.
  final DateTime? today;
  const SemesterCoursesScreen({super.key, required this.studentId, required this.semester, this.service, this.today});
  @override
  State<SemesterCoursesScreen> createState() => _SemesterCoursesScreenState();
}

class _SemesterCoursesScreenState extends State<SemesterCoursesScreen> {
  late final service = widget.service ?? AdminService();
  late final today = widget.today ?? DateTime.now();
  late int semester = widget.semester;
  bool loading = true;
  bool saving = false;
  String? error;
  String? serverError;
  String? savedTerm;
  late String term = currentAcademicTerm(today);
  List<Map<String, dynamic>> options = [];
  final Set<String> selected = {};
  // Nomor permintaan terakhir: respons lama yang datang belakangan diabaikan.
  int _requestId = 0;

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    final requestId = ++_requestId;
    setState(() { loading = true; error = null; serverError = null; });
    try {
      final data = await service.getCourseOptions(widget.studentId, semester);
      if (requestId != _requestId) return;
      options = [for (final item in data['options'] as List) Map<String, dynamic>.from(item)];
      selected
        ..clear()
        ..addAll(options.where((option) => option['selected'] == true).map((option) => option['id'].toString()));
      savedTerm = data['academicTerm']?.toString();
      term = savedTerm ?? currentAcademicTerm(today);
    } on DioException catch (e) {
      if (requestId == _requestId) error = ApiClient.mapError(e);
    } finally {
      if (mounted && requestId == _requestId) setState(() => loading = false);
    }
  }

  void _toggle(Map<String, dynamic> option) {
    final id = option['id'].toString();
    // MK yang sudah ada pengumpulan tidak boleh dilepas.
    if (option['locked'] == true && selected.contains(id)) return;
    setState(() => selected.contains(id) ? selected.remove(id) : selected.add(id));
  }

  int get totalCredits => options
      .where((option) => selected.contains(option['id'].toString()))
      .fold(0, (sum, option) => sum + ((option['credits'] as num?)?.toInt() ?? 0));

  Future<void> _save() async {
    setState(() { saving = true; serverError = null; });
    try {
      // Urutan mengikuti daftar opsi agar mudah dibaca di audit.
      final ids = [for (final option in options) if (selected.contains(option['id'].toString())) option['id'].toString()];
      await service.setSemesterCourses(widget.studentId, semester, term, ids);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Mata kuliah semester $semester disimpan.')));
      await _load();
    } on DioException catch (e) {
      serverError = ApiClient.mapError(e);
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  Widget _tag(String text) => Container(
    margin: const EdgeInsets.only(left: AppSpacing.xs),
    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: 2),
    decoration: BoxDecoration(color: AppColors.primaryLight, borderRadius: BorderRadius.circular(6)),
    child: Text(text, style: AppText.support.copyWith(color: AppColors.primary, fontSize: 11)),
  );

  Widget _option(Map<String, dynamic> option) {
    final id = option['id'].toString();
    final checked = selected.contains(id);
    final locked = option['locked'] == true && checked;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: AppCard(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm),
        onTap: () => _toggle(option),
        child: Row(children: [
          Checkbox(value: checked, onChanged: locked ? null : (_) => _toggle(option)),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(option['name']?.toString() ?? '-', style: AppText.bodyMedium),
            Text('${option['code']} · ${option['credits']} SKS', style: AppText.support),
          ])),
          if (option['isGeneral'] == true) _tag('Umum'),
          if (option['otherProgram'] == true) _tag('Prodi lain'),
          if (locked)
            const Padding(
              padding: EdgeInsets.only(left: AppSpacing.xs),
              child: Tooltip(message: 'Sudah ada pengumpulan tugas', child: Icon(Icons.lock_rounded, size: 18, color: AppColors.textSecondary)),
            ),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Atur Mata Kuliah')),
    body: ListView(padding: const EdgeInsets.all(AppSpacing.lg), children: [
      Text('Semester', style: AppText.bodyMedium),
      const SizedBox(height: AppSpacing.sm),
      Wrap(spacing: AppSpacing.sm, runSpacing: AppSpacing.sm, children: [
        for (var value = 1; value <= 8; value++)
          ChoiceChip(
            label: Text('$value'),
            selected: semester == value,
            onSelected: (_) {
              if (semester == value) return;
              setState(() => semester = value);
              _load();
            },
          ),
      ]),
      const SizedBox(height: AppSpacing.lg),
      if (loading)
        const Column(children: [SkeletonCard(), SizedBox(height: AppSpacing.md), SkeletonCard()])
      else if (error != null)
        ErrorState(message: error!, onRetry: _load)
      else ...[
        Text('Tahun akademik', style: AppText.bodyMedium),
        const SizedBox(height: AppSpacing.sm),
        DropdownButtonFormField<String>(
          key: ValueKey('term-$semester'),
          initialValue: term,
          items: [for (final choice in academicTermChoices(today, savedTerm)) DropdownMenuItem(value: choice, child: Text(choice))],
          onChanged: (value) => setState(() => term = value ?? term),
        ),
        const SizedBox(height: AppSpacing.lg),
        Text('MK prodi mahasiswa semester $semester + MK umum', style: AppText.support),
        const SizedBox(height: AppSpacing.sm),
        if (options.isEmpty)
          const EmptyState(icon: Icons.menu_book_rounded, title: 'Belum ada mata kuliah untuk semester ini.', description: 'Tambahkan mata kuliah dari menu Kelola › Mata Kuliah.')
        else
          for (final option in options) _option(option),
        const SizedBox(height: AppSpacing.md),
        FormErrorText(message: serverError),
        PrimaryButton(label: 'Simpan (${selected.length} MK · $totalCredits SKS)', loading: saving, onPressed: _save),
      ],
    ]),
  );
}
