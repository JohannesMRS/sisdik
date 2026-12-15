import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../core/formatters.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/list_group.dart';
import '../../core/widgets/profile_avatar.dart';
import '../../core/widgets/status_text.dart';

/// Daftar mahasiswa satu rombel perwalian; data dibawa dari "Kelas Saya".
class AdviseeScreen extends StatelessWidget {
  final Map<String, dynamic> advisee;
  const AdviseeScreen({super.key, required this.advisee});

  static const _statusLabels = {'cuti': 'Cuti', 'lulus': 'Lulus', 'keluar': 'Keluar'};

  @override
  Widget build(BuildContext context) {
    final group = Map<String, dynamic>.from(advisee['classGroup'] as Map? ?? {});
    final students = List<dynamic>.from(advisee['students'] as List? ?? []);
    return Scaffold(
      appBar: AppBar(title: Text('Perwalian ${group['name'] ?? ''}')),
      body: students.isEmpty
        ? const EmptyState(icon: Icons.groups_2_outlined, title: 'Belum ada mahasiswa.', description: 'Rombel ini belum memiliki anggota.')
        : ListView(padding: const EdgeInsets.fromLTRB(AppSpacing.gutter, AppSpacing.s8, AppSpacing.gutter, AppSpacing.s32), children: [
            ListGroup(children: [
              for (final item in students)
                Builder(builder: (_) {
                  final student = Map<String, dynamic>.from(item);
                  final status = _statusLabels[student['status']];
                  return ListRow(
                    onTap: student['id'] == null ? null : () => context.push('/users/${student['id']}'),
                    leading: ProfileAvatar(name: student['name']?.toString(), size: 32),
                    title: Text(student['name']?.toString() ?? ''),
                    subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('${student['nim'] ?? ''}${student['semester'] == null ? '' : ' · Smt ${student['semester']}'}', style: AppText.dataCaption),
                      Text('IPK ${student['gpa'] == null ? '-' : formatGpa(student['gpa'])} · ${student['totalCredits'] ?? 0} SKS',
                        style: AppText.caption.copyWith(color: AppColors.inkMuted)),
                      if (status != null) StatusText(text: status, icon: Icons.info_outline_rounded, color: AppColors.amber),
                    ]),
                  );
                }),
            ]),
          ]),
    );
  }
}
