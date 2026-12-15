import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../core/validators.dart';
import '../../core/widgets/app_text_field.dart';

/// Fase 4B: isian profil yang diisi admin (jenis kelamin, email, WA, dan gelar untuk dosen).
/// Dimiliki oleh State form; panggil [dispose] di dispose form.
class AdminProfileFields {
  final bool withTitles;
  final email = TextEditingController();
  final phone = TextEditingController();
  final titlePrefix = TextEditingController();
  final titleSuffix = TextEditingController();
  String? gender;
  Map<String, String?> errors = {};

  AdminProfileFields({this.withTitles = false});

  void load(Map<String, dynamic> data) {
    gender = data['gender']?.toString();
    email.text = data['email']?.toString() ?? '';
    phone.text = data['phone']?.toString() ?? '';
    titlePrefix.text = data['academicTitlePrefix']?.toString() ?? '';
    titleSuffix.text = data['academicTitleSuffix']?.toString() ?? '';
  }

  /// true bila valid; pesan per isian disimpan di [errors].
  bool validate() {
    errors = {'email': validateEmail(email.text), 'phone': validatePhone(phone.text)};
    return errors.values.every((value) => value == null);
  }

  /// String kosong dikirim apa adanya: server menganggapnya "hapus".
  Map<String, dynamic> body() => {
    'gender': gender,
    'email': email.text.trim(),
    'phone': phone.text.trim(),
    if (withTitles) 'academicTitlePrefix': titlePrefix.text.trim(),
    if (withTitles) 'academicTitleSuffix': titleSuffix.text.trim(),
  };

  void dispose() {
    email.dispose();
    phone.dispose();
    titlePrefix.dispose();
    titleSuffix.dispose();
  }
}

class AdminProfileFieldsSection extends StatelessWidget {
  final AdminProfileFields fields;
  final ValueChanged<String?> onGenderChanged;

  const AdminProfileFieldsSection({super.key, required this.fields, required this.onGenderChanged});

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
    Text('Jenis kelamin', style: AppText.label),
    const SizedBox(height: AppSpacing.s8),
    SegmentedButton<String>(
      segments: const [
        ButtonSegment(value: '', label: Text('Belum diisi')),
        ButtonSegment(value: 'L', label: Text('Laki-laki')),
        ButtonSegment(value: 'P', label: Text('Perempuan')),
      ],
      selected: {fields.gender ?? ''},
      showSelectedIcon: false,
      onSelectionChanged: (value) => onGenderChanged(value.first.isEmpty ? null : value.first),
    ),
    if (fields.withTitles) ...[
      const SizedBox(height: AppSpacing.s20),
      AppTextField(key: const Key('admin-title-prefix'), label: 'Gelar depan', controller: fields.titlePrefix, hintText: 'mis. Dr.'),
      const SizedBox(height: AppSpacing.s20),
      AppTextField(key: const Key('admin-title-suffix'), label: 'Gelar belakang', controller: fields.titleSuffix, hintText: 'mis. S.Kom., M.Kom.'),
    ],
    const SizedBox(height: AppSpacing.s20),
    AppTextField(
      key: const Key('admin-email'), label: 'Email', controller: fields.email, errorText: fields.errors['email'],
      keyboardType: TextInputType.emailAddress,
    ),
    const SizedBox(height: AppSpacing.s20),
    AppTextField(
      key: const Key('admin-phone'), label: 'No. WhatsApp', controller: fields.phone, errorText: fields.errors['phone'],
      keyboardType: TextInputType.phone, hintText: '08…', monospace: true,
    ),
  ]);
}
