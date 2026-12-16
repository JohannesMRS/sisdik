import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

/// Salam sesuai jam lokal: 04–10 pagi, 11–14 siang, 15–17 sore, selainnya malam.
String greetingFor(DateTime now) {
  final hour = now.hour;
  if (hour >= 4 && hour <= 10) return 'Selamat pagi';
  if (hour >= 11 && hour <= 14) return 'Selamat siang';
  if (hour >= 15 && hour <= 17) return 'Selamat sore';
  return 'Selamat malam';
}

/// Kata pertama dari nama lengkap, atau '' bila kosong.
String firstName(String? name) {
  final parts = (name ?? '').trim().split(RegExp(r'\s+'));
  return parts.first;
}

/// "Selamat malam, Budi!" — tanpa nama menjadi "Selamat malam!".
String homeGreeting(DateTime now, String? name) {
  final first = firstName(name);
  return first.isEmpty ? '${greetingFor(now)}!' : '${greetingFor(now)}, $first!';
}

/// Kepala Beranda satu baris di latar halaman: sapaan tebal, lonceng Pengumuman (titik bila ada yang baru), avatar.
class HomeHeader extends StatelessWidget {
  final String greeting;
  final bool hasNew;
  final VoidCallback onBell;
  final Widget? avatar;
  final Widget? summary;

  const HomeHeader({super.key, required this.greeting, required this.hasNew, required this.onBell, this.avatar, this.summary});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(AppSpacing.gutter, AppSpacing.s16, AppSpacing.s8, 0),
    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        Expanded(
          child: Semantics(
            header: true,
            child: Text(greeting, style: AppText.title, maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
        ),
        IconButton(
          tooltip: hasNew ? 'Pengumuman, ada yang baru' : 'Pengumuman',
          onPressed: onBell,
          icon: Stack(clipBehavior: Clip.none, children: [
            const Icon(Icons.notifications_none_rounded, size: AppIconSize.md, color: AppColors.ink),
            if (hasNew)
              Positioned(
                right: 1,
                top: 1,
                child: Container(
                  width: 9,
                  height: 9,
                  decoration: BoxDecoration(color: AppColors.danger, shape: BoxShape.circle, border: Border.all(color: AppColors.background, width: 1.5)),
                ),
              ),
          ]),
        ),
        if (avatar != null) ...[const SizedBox(width: AppSpacing.s4), avatar!, const SizedBox(width: AppSpacing.s8)],
      ]),
      if (summary != null) Padding(padding: const EdgeInsets.only(top: AppSpacing.s4, right: AppSpacing.s8), child: summary!),
    ]),
  );
}
