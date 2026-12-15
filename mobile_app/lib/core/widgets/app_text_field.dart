import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

/// Field dengan label terlihat di atasnya (DESIGN_SYSTEM.md §6.2).
/// `prefixIcon` tetap diterima tetapi tidak dirender: label sudah cukup, ikon dekoratif dihapus.
/// `monospace` untuk NIM/NIP agar 0/O dan 1/l/I mudah dibedakan.
class AppTextField extends StatelessWidget {
  final String label;
  final TextEditingController? controller;
  final String? errorText;
  final bool obscureText;
  final Widget? suffixIcon;
  final IconData? prefixIcon;
  final TextInputType? keyboardType;
  final ValueChanged<String>? onChanged;
  final String? hintText;
  final bool monospace;
  final int maxLines;
  final int? maxLength;

  const AppTextField({
    super.key,
    required this.label,
    this.controller,
    this.errorText,
    this.obscureText = false,
    this.suffixIcon,
    this.prefixIcon,
    this.keyboardType,
    this.onChanged,
    this.hintText,
    this.monospace = false,
    this.maxLines = 1,
    this.maxLength,
  });

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(label, style: AppText.label),
      const SizedBox(height: AppSpacing.s8),
      TextField(
        controller: controller,
        obscureText: obscureText,
        keyboardType: keyboardType,
        maxLines: obscureText ? 1 : maxLines,
        maxLength: maxLength,
        onChanged: onChanged,
        style: monospace ? AppText.data.copyWith(fontSize: 16, height: 24 / 16) : AppText.body,
        decoration: InputDecoration(
          hintText: hintText,
          errorText: errorText,
          errorMaxLines: 3,
          suffixIcon: suffixIcon,
        ),
      ),
    ],
  );
}
