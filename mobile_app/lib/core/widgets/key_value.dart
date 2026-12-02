import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

/// Pasangan label kecil + nilai tanpa ikon (DESIGN_SYSTEM.md §6.5).
/// `isData` memakai font mono untuk NIM, NIP, kode MK, IPK, dan jam.
class KeyValue extends StatelessWidget {
  final String label;
  final String value;
  final bool isData;
  final bool large;

  const KeyValue({super.key, required this.label, required this.value, this.isData = false, this.large = false});

  @override
  Widget build(BuildContext context) {
    final valueStyle = large ? AppText.dataLarge : (isData ? AppText.data : AppText.bodyMedium);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label, style: AppText.caption),
        const SizedBox(height: 2),
        Text(value, style: valueStyle),
      ],
    );
  }
}

/// Beberapa [KeyValue] dalam satu baris, dipisah garis vertikal tipis, tanpa kartu.
class KeyValueRow extends StatelessWidget {
  final List<Widget> children;

  /// Bobot lebar tiap kolom; default sama rata.
  final List<int>? flex;

  const KeyValueRow({super.key, required this.children, this.flex});

  @override
  Widget build(BuildContext context) => IntrinsicHeight(
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (index, child) in children.indexed) ...[
          if (index > 0)
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: AppSpacing.s12),
              child: VerticalDivider(width: 1, thickness: 1, color: AppColors.hairline),
            ),
          Expanded(flex: flex?[index] ?? 1, child: Align(alignment: Alignment.topLeft, child: child)),
        ],
      ],
    ),
  );
}
