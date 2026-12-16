import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'profile_widgets.dart';
import '../../core/widgets/tonal_icon.dart';
import '../../core/widgets/list_group.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/api_client.dart';
import '../../core/formatters.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/error_state.dart';
import '../../core/widgets/profile_avatar.dart';
import '../../core/widgets/secondary_button.dart';
import '../../core/widgets/skeleton_box.dart';
import '../../services/profile_service.dart';

Future<bool> _launch(Uri uri) => launchUrl(uri, mode: LaunchMode.externalApplication);

const _roleLabels = {'student': 'Mahasiswa', 'lecturer': 'Dosen', 'admin': 'Admin'};

/// Fase 4B: profil pengguna lain. Kontak (Email/WhatsApp) hanya tampil bila server mengirimnya.
class UserProfileScreen extends StatefulWidget {
  final String userId;
  final ProfileService? service;
  final Future<bool> Function(Uri uri)? launcher;

  const UserProfileScreen({super.key, required this.userId, this.service, this.launcher});

  @override
  State<UserProfileScreen> createState() => _UserProfileScreenState();
}

class _UserProfileScreenState extends State<UserProfileScreen> {
  late final service = widget.service ?? ProfileService();
  Map<String, dynamic>? profile;
  String? error;
  bool loading = true;

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    setState(() { loading = true; error = null; });
    try {
      profile = await service.getUserProfile(widget.userId);
    } on DioException catch (e) {
      error = ApiClient.mapError(e);
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> _open(Uri uri) async {
    final opened = await (widget.launcher ?? _launch)(uri);
    if (!opened && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Aplikasi tidak dapat dibuka.')));
    }
  }

  Widget _body() {
    final p = profile!;
    final name = displayNameWithTitle(p['academicTitlePrefix'], p['fullName'], p['academicTitleSuffix']);
    final program = p['studyProgram'] is Map ? p['studyProgram']['name']?.toString() : null;
    final email = p['email']?.toString();
    final phone = p['phone']?.toString();
    final hasContact = p.containsKey('email') || p.containsKey('phone');
    final bio = p['bio']?.toString();
    return ListView(padding: const EdgeInsets.fromLTRB(AppSpacing.gutter, AppSpacing.s8, AppSpacing.gutter, AppSpacing.s32), children: [
      // Kepala rata tengah, sama dengan Profil saya.
      Center(child: ProfileAvatar(name: p['fullName']?.toString(), size: 96)),
      const SizedBox(height: AppSpacing.s12),
      Semantics(header: true, child: Text(name, style: AppText.title, textAlign: TextAlign.center)),
      Text([_roleLabels[p['role']] ?? '', ?program].join(' · '), style: AppText.caption, textAlign: TextAlign.center),
      const SizedBox(height: AppSpacing.s24),
      ListGroup(children: [
        if (p['identifier'] != null)
          ProfileInfoRow(icon: Icons.badge_outlined, label: p['role'] == 'student' ? 'NIM' : 'NIP', value: p['identifier'].toString(), isData: true),
        ProfileInfoRow(icon: Icons.wc_rounded, label: 'Jenis kelamin', value: genderLabel(p['gender'])),
        ProfileInfoRow(icon: Icons.notes_rounded, label: 'Bio', value: bio == null || bio.isEmpty ? '-' : bio),
        if (hasContact) ...[
          ProfileInfoRow(icon: Icons.mail_outline_rounded, label: 'Email', value: email ?? '-', tone: Tone.secondary),
          ProfileInfoRow(icon: Icons.chat_outlined, label: 'WhatsApp', value: formatPhone(phone), isData: true, tone: Tone.success),
        ],
      ]),
      const SizedBox(height: AppSpacing.s16),
      if (hasContact) ...[
        if (email != null && email.isNotEmpty) ...[
          SecondaryButton(label: 'Kirim email', icon: Icons.mail_outline_rounded, onPressed: () => _open(Uri(scheme: 'mailto', path: email))),
          const SizedBox(height: AppSpacing.s8),
        ],
        if (phone != null && phone.isNotEmpty)
          SecondaryButton(label: 'Chat WhatsApp', icon: Icons.chat_outlined, onPressed: () => _open(Uri.parse('https://wa.me/$phone'))),
      ] else
        Text('Kontak hanya terlihat oleh dosen pengampu atau dosen wali.', style: AppText.caption.copyWith(color: AppColors.inkMuted)),
    ]);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Profil')),
    body: loading
      ? const Padding(padding: EdgeInsets.all(AppSpacing.gutter), child: SkeletonCard())
      : error != null ? ErrorState(message: error!, onRetry: _load) : _body(),
  );
}
