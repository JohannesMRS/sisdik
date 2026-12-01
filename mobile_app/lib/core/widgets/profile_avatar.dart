import 'dart:typed_data';

import 'package:flutter/material.dart';
import '../formatters.dart';
import '../theme/app_theme.dart';

/// Foto profil bulat; tanpa foto atau foto gagal dimuat → inisial di lingkaran biru muda.
class ProfileAvatar extends StatelessWidget {
  final String? name;
  final Uint8List? photo;
  final double size;

  const ProfileAvatar({super.key, required this.name, this.photo, this.size = 40});

  @override
  Widget build(BuildContext context) {
    final fallback = Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: const BoxDecoration(color: AppColors.primaryLight, shape: BoxShape.circle),
      child: Text(
        initials(name),
        style: TextStyle(fontFamily: 'Manrope', fontWeight: FontWeight.w700, color: AppColors.primary, fontSize: size * 0.38),
      ),
    );
    if (photo == null || photo!.isEmpty) return fallback;
    return ClipOval(
      child: Image.memory(
        photo!,
        width: size,
        height: size,
        fit: BoxFit.cover,
        gaplessPlayback: true,
        errorBuilder: (_, _, _) => fallback,
      ),
    );
  }
}
