import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../../providers/auth_provider.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/list_group.dart';
import '../../core/widgets/status_text.dart';

/// Label jabatan dosen.
const positionLabels = {
  'kajur': 'Ketua Jurusan',
  'sekjur': 'Sekretaris Jurusan',
  'kaprodi': 'Ketua Program Studi',
  'kalab': 'Kepala Laboratorium',
};

/// Cakupan admin yang login. Tanpa AuthProvider (mis. test lama) dianggap admin jurusan.
class AdminScopeInfo {
  final bool isDepartment;
  final Map<String, dynamic>? studyProgram;
  const AdminScopeInfo({required this.isDepartment, this.studyProgram});

  static AdminScopeInfo of(BuildContext context) {
    try {
      final auth = Provider.of<AuthProvider>(context, listen: false);
      return AdminScopeInfo(isDepartment: auth.isDepartmentAdmin, studyProgram: auth.adminStudyProgram);
    } on ProviderNotFoundException {
      return const AdminScopeInfo(isDepartment: true);
    }
  }
}

/// Baris menu admin: ikon polos, judul, keterangan opsional, dan chevron.
/// Ditempatkan di dalam `ListGroup` (bukan satu kartu per menu).
class AdminMenuCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback onTap;

  const AdminMenuCard({super.key, required this.icon, required this.title, required this.onTap, this.subtitle});

  @override
  Widget build(BuildContext context) => ListRow(
    leading: Icon(icon),
    title: Text(title, style: AppText.bodyMedium),
    subtitle: subtitle == null ? null : Text(subtitle!),
    onTap: onTap,
  );
}

/// Pesan galat di bawah form (mis. pesan 409 dari server): ikon + teks agar tidak hanya dibedakan warna.
class FormErrorText extends StatelessWidget {
  final String? message;
  const FormErrorText({super.key, this.message});

  @override
  Widget build(BuildContext context) => message == null
      ? const SizedBox.shrink()
      : Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.s12),
          child: StatusText(text: message!, icon: Icons.error_outline_rounded, color: AppColors.danger),
        );
}

/// Chip prodi di atas daftar (khusus admin jurusan): "Semua prodi" + kode tiap prodi.
class ProgramFilterChips extends StatelessWidget {
  final List<dynamic> programs;
  final String? selectedId;
  final ValueChanged<String?> onChanged;
  const ProgramFilterChips({super.key, required this.programs, required this.selectedId, required this.onChanged});

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    child: Row(
      children: [
        ChoiceChip(label: const Text('Semua prodi'), selected: selectedId == null, onSelected: (_) => onChanged(null)),
        for (final program in programs) ...[
          const SizedBox(width: AppSpacing.s8),
          ChoiceChip(
            label: Text(program['code'].toString()),
            tooltip: program['name']?.toString(),
            selected: selectedId == program['id'].toString(),
            onSelected: (_) => onChanged(program['id'].toString()),
          ),
        ],
      ],
    ),
  );
}

/// Daftar ringkas kelas (detail mahasiswa/dosen/MK). Ketuk → detail kelas.
class ClassSummaryList extends StatelessWidget {
  final List<dynamic> classes;
  final String emptyTitle;
  final String emptyDescription;
  final VoidCallback? onReturn;
  const ClassSummaryList({super.key, required this.classes, required this.emptyTitle, required this.emptyDescription, this.onReturn});

  String _subtitle(Map<String, dynamic> item) {
    final lecturers = (item['lecturers'] as List? ?? const [])
        .map((l) => l['isCoordinator'] == true ? '${l['name']} (Koordinator)' : l['name'])
        .join(', ');
    return [
      item['classGroupName'],
      item['period']?['label'],
      if (item['isCoordinator'] == true) 'Koordinator',
      if (item['removedAt'] != null) 'Dikeluarkan',
      if (lecturers.isNotEmpty && item['isCoordinator'] == null) lecturers,
    ].whereType<Object>().join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    if (classes.isEmpty) return EmptyState(icon: Icons.class_outlined, title: emptyTitle, description: emptyDescription);
    return ListGroup(
      children: [
        for (final item in classes)
          ListRow(
            onTap: () async {
              await context.push('/admin/classes/${item['id']}');
              onReturn?.call();
            },
            title: Text('${item['course']?['code']} · ${item['course']?['name']}'),
            subtitle: Text(_subtitle(Map<String, dynamic>.from(item)), style: AppText.caption),
          ),
      ],
    );
  }
}
