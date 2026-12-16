import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/formatters.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/list_group.dart';
import '../../core/widgets/profile_avatar.dart';
import '../../core/widgets/tonal_icon.dart';
import '../../providers/auth_provider.dart';
import 'profile_photo_sheet.dart';

/// Kepala Profil rata tengah: foto 96 (ketuk untuk mengganti), nama, peran, lalu tombol "Ganti foto".
class ProfileHeader extends StatelessWidget {
  final String? name;
  final String roleLabel;

  const ProfileHeader({super.key, required this.name, required this.roleLabel});

  @override
  Widget build(BuildContext context) {
    final photo = context.watch<AuthProvider>().photoBytes;
    // Lebar penuh agar avatar dan nama selalu tepat di tengah layar.
    return SizedBox(width: double.infinity, child: Column(crossAxisAlignment: CrossAxisAlignment.center, children: [
      Semantics(
        button: true,
        label: 'Ganti foto profil',
        excludeSemantics: true,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: () => ProfilePhotoSheet.show(context),
            child: ProfileAvatar(name: name, photo: photo, size: 96),
          ),
        ),
      ),
      const SizedBox(height: AppSpacing.s12),
      Semantics(
        header: true,
        child: Text(name ?? '-', style: AppText.title, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis),
      ),
      const SizedBox(height: 2),
      Text(roleLabel, style: AppText.caption, textAlign: TextAlign.center),
      TextButton(onPressed: () => ProfilePhotoSheet.show(context), child: const Text('Ganti foto')),
    ]));
  }
}

/// Satu baris informasi profil: ikon tonal, label kecil di atas nilai (rata kiri).
class ProfileInfoRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final bool isData;
  final Tone tone;

  const ProfileInfoRow({super.key, required this.icon, required this.label, required this.value, this.isData = false, this.tone = Tone.primary});

  @override
  Widget build(BuildContext context) => ListRow(
    leading: Icon(icon),
    leadingTone: tone,
    title: Text(label, style: AppText.caption),
    subtitle: Text(value, style: isData ? AppText.data : AppText.body),
  );
}

/// Baris menu di dalam grup pengaturan: ikon tonal (warna per kategori), judul, keterangan, dan chevron/kontrol di kanan.
class ProfileMenuTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback? onTap;
  final Widget? trailing;
  final bool destructive;
  final Tone tone;

  const ProfileMenuTile({super.key, required this.icon, required this.title, this.subtitle, this.onTap, this.trailing, this.destructive = false, this.tone = Tone.primary});

  @override
  Widget build(BuildContext context) {
    final color = destructive ? AppColors.danger : AppColors.ink;
    return ListRow(
      leading: Icon(icon),
      leadingTone: destructive ? Tone.danger : tone,
      title: Text(title, style: AppText.bodyMedium.copyWith(color: color)),
      subtitle: subtitle == null ? null : Text(subtitle!),
      trailing: trailing,
      onTap: onTap,
    );
  }
}

/// Riwayat perubahan password sebagai satu grup: jenis perubahan di kiri, waktu (mono) di kanan.
class PasswordHistoryCard extends StatelessWidget {
  final List<dynamic> histories;

  const PasswordHistoryCard({super.key, required this.histories});

  @override
  Widget build(BuildContext context) => ListGroup(children: [
    if (histories.isEmpty)
      Padding(
        padding: const EdgeInsets.all(AppSpacing.s16),
        child: Text('Belum ada riwayat perubahan password.', style: AppText.body.copyWith(color: AppColors.inkMuted)),
      )
    else
      for (final item in histories)
        ListRow(
          leading: const Icon(Icons.history_rounded),
          leadingTone: Tone.gold,
          title: Text(passwordChangeLabel(item['type']), style: AppText.bodyMedium),
          trailing: Text(
            formatDateTime(parseDeadline(item['changedAt'])),
            style: AppText.dataCaption,
          ),
        ),
  ]);
}
