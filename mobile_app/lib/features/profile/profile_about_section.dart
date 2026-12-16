import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import '../../core/api_client.dart';
import '../../core/formatters.dart';
import '../../core/theme/app_theme.dart';
import '../../core/validators.dart';
import '../../core/widgets/app_bottom_sheet.dart';
import '../../core/widgets/app_text_field.dart';
import '../../core/widgets/list_group.dart';
import '../../core/widgets/tonal_icon.dart';
import 'profile_widgets.dart';
import '../../core/widgets/primary_button.dart';
import '../../core/widgets/section_header.dart';
import '../../services/profile_service.dart';

/// Fase 4B: "Tentang & kontak" di Profil saya. Bio/email/WA diubah sendiri; gelar & jenis kelamin oleh admin.
class ProfileAboutSection extends StatelessWidget {
  final Map<String, dynamic> profile;
  final ValueChanged<Map<String, dynamic>> onUpdated;
  final ProfileService? service;

  const ProfileAboutSection({super.key, required this.profile, required this.onUpdated, this.service});

  String get _title => [profile['academicTitlePrefix'], profile['academicTitleSuffix']]
      .where((part) => part != null && part.toString().trim().isNotEmpty).join(' · ');

  Future<void> _edit(BuildContext context) async {
    final saved = await AppBottomSheet.show<Map<String, dynamic>>(
      context,
      title: 'Ubah profil',
      child: ProfileEditSheet(profile: profile, service: service ?? ProfileService()),
    );
    if (saved != null) onUpdated(saved);
  }

  @override
  Widget build(BuildContext context) {
    final bio = profile['bio']?.toString();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SectionHeader(title: 'Tentang & kontak', actionLabel: 'Ubah', onAction: () => _edit(context)),
      ListGroup(children: [
        if (profile['role'] == 'lecturer') ProfileInfoRow(icon: Icons.workspace_premium_outlined, label: 'Gelar', value: _title.isEmpty ? '-' : _title),
        ProfileInfoRow(icon: Icons.wc_rounded, label: 'Jenis kelamin', value: genderLabel(profile['gender'])),
        ProfileInfoRow(icon: Icons.mail_outline_rounded, label: 'Email', value: (profile['email'] ?? '-').toString(), tone: Tone.secondary),
        ProfileInfoRow(icon: Icons.chat_outlined, label: 'WhatsApp', value: formatPhone(profile['phone']), isData: true, tone: Tone.success),
        ProfileInfoRow(icon: Icons.notes_rounded, label: 'Bio', value: bio == null || bio.isEmpty ? '-' : bio),
      ]),
      const SizedBox(height: AppSpacing.s8),
      Text('Gelar dan jenis kelamin diubah oleh admin.', style: AppText.caption.copyWith(color: AppColors.inkMuted)),
    ]);
  }
}

/// Form bio/email/WA di bottom sheet; menutup sheet dengan nilai tersimpan dari server.
class ProfileEditSheet extends StatefulWidget {
  final Map<String, dynamic> profile;
  final ProfileService service;

  const ProfileEditSheet({super.key, required this.profile, required this.service});

  @override
  State<ProfileEditSheet> createState() => _ProfileEditSheetState();
}

class _ProfileEditSheetState extends State<ProfileEditSheet> {
  late final bio = TextEditingController(text: widget.profile['bio']?.toString() ?? '');
  late final email = TextEditingController(text: widget.profile['email']?.toString() ?? '');
  late final phone = TextEditingController(text: widget.profile['phone']?.toString() ?? '');
  String? emailError;
  String? phoneError;
  String? error;
  bool saving = false;

  @override
  void dispose() {
    bio.dispose();
    email.dispose();
    phone.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() {
      emailError = validateEmail(email.text);
      phoneError = validatePhone(phone.text);
      error = null;
    });
    if (emailError != null || phoneError != null) return;
    setState(() => saving = true);
    try {
      final saved = await widget.service.updateMyProfile({'bio': bio.text.trim(), 'email': email.text.trim(), 'phone': phone.text.trim()});
      if (mounted) Navigator.of(context).pop(saved);
    } on DioException catch (e) {
      if (mounted) setState(() => error = ApiClient.mapError(e));
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.gutter),
    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      AppTextField(key: const Key('profile-bio'), label: 'Bio', controller: bio, maxLines: 3, maxLength: 300),
      const SizedBox(height: AppSpacing.s12),
      AppTextField(key: const Key('profile-email'), label: 'Email', controller: email, errorText: emailError, keyboardType: TextInputType.emailAddress),
      const SizedBox(height: AppSpacing.s12),
      AppTextField(
        key: const Key('profile-phone'), label: 'No. WhatsApp', controller: phone, errorText: phoneError,
        keyboardType: TextInputType.phone, hintText: '08…', monospace: true,
      ),
      if (error != null) ...[
        const SizedBox(height: AppSpacing.s8),
        Text(error!, style: AppText.caption.copyWith(color: AppColors.danger)),
      ],
      const SizedBox(height: AppSpacing.s16),
      PrimaryButton(label: 'Simpan', loading: saving, onPressed: saving ? null : _save),
    ]),
  );
}
