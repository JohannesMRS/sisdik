import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import '../../core/widgets/tonal_icon.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../../core/api_client.dart';
import '../../core/widgets/confirm_dialog.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/error_state.dart';
import '../../core/widgets/skeleton_box.dart';
import '../profile/profile_about_section.dart';
import '../profile/profile_widgets.dart';
import '../../core/widgets/secondary_button.dart';
import '../../core/widgets/section_header.dart';
import '../../core/widgets/list_group.dart';
import '../../core/theme/app_theme.dart';
import '../../providers/auth_provider.dart';
import '../../services/student_service.dart';
import '../../services/biometric_service.dart';
import '../auth/face_enrollment_section.dart';
import '../../core/formatters.dart';

class ProfileScreen extends StatefulWidget {
  // Dapat diganti saat pengujian.
  final StudentService? service;
  final BiometricService? biometric;
  const ProfileScreen({super.key, this.service, this.biometric});
  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  late final service = widget.service ?? StudentService();
  late final biometric = widget.biometric ?? BiometricService();
  bool loading = true;
  bool biometricSupported = false;
  bool biometricBusy = false;
  String? error;
  Map<String, dynamic>? profile;
  List<dynamic> histories = [];

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    setState(() { loading = true; error = null; });
    try {
      profile = await service.getProfile();
      // Samakan data Dashboard dengan profil terbaru dari server.
      if (mounted) context.read<AuthProvider>().applyProfile(profile!);
      histories = await service.getPasswordHistories();
      biometricSupported = await biometric.supportsFace();
    }
    on DioException catch (e) { error = ApiClient.mapError(e); }
    finally { if (mounted) setState(() => loading = false); }
  }

  Future<void> _toggleBiometric() async {
    if (profile == null) return;
    setState(() => biometricBusy = true);
    final auth = context.read<AuthProvider>();
    try {
      final deviceId = await biometric.getDeviceId();
      final identifier = profile!['identifier'].toString();
      final enabled = profile!['biometricEnabled'] == true;
      if (!mounted) return;
      if (enabled) {
        await auth.disableBiometric(deviceId);
        await biometric.deleteToken(identifier);
        profile = {...profile!, 'biometricEnabled': false};
      } else {
        if (!await biometric.authenticate()) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Verifikasi wajah dibatalkan.')));
          }
          return;
        }
        if (!context.mounted) return;
        final result = await auth.enableBiometric(deviceId);
        await biometric.saveToken(identifier, result['token'].toString());
        profile = {...profile!, 'biometricEnabled': true};
      }
    } on DioException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(ApiClient.mapError(e))));
      }
    } finally {
      if (mounted) setState(() => biometricBusy = false);
    }
  }

  Future<void> _logout() async {
    final confirmed = await ConfirmDialog.show(context, title: 'Keluar', content: 'Apakah Anda yakin ingin keluar?', actionLabel: 'Keluar', destructive: true);
    if (confirmed && mounted) await context.read<AuthProvider>().logout();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Profil')),
    body: loading
      ? ListView(padding: const EdgeInsets.all(AppSpacing.gutter), children: const [SkeletonCard(), SizedBox(height: AppSpacing.s12), SkeletonCard()])
      : error != null
        ? ErrorState(message: error!, onRetry: _load)
        : profile == null
          ? const EmptyState(title: 'Profil tidak tersedia.', description: '')
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(padding: const EdgeInsets.fromLTRB(AppSpacing.gutter, AppSpacing.s16, AppSpacing.gutter, AppSpacing.s32), children: [
                ProfileHeader(name: profile!['name']?.toString(), roleLabel: 'Mahasiswa'),
                const SizedBox(height: AppSpacing.s16),
                // Identitas akademik: satu grup, ikon + label di atas nilai.
                ListGroup(children: [
                  ProfileInfoRow(icon: Icons.badge_outlined, label: 'NIM', value: (profile!['nim'] ?? profile!['identifier'] ?? '-').toString(), isData: true),
                  ProfileInfoRow(icon: Icons.account_balance_outlined, label: 'Program studi', value: profile!['studyProgram']?.toString() ?? '-', tone: Tone.secondary),
                  ProfileInfoRow(icon: Icons.school_outlined, label: 'IPK', value: formatGpa(profile!['gpa']), isData: true, tone: Tone.gold),
                ]),
                const SizedBox(height: AppSpacing.section),
                ProfileAboutSection(
                  profile: profile!,
                  onUpdated: (saved) {
                    setState(() => profile = {...profile!, ...saved});
                    context.read<AuthProvider>().applyProfile(saved);
                  },
                ),
                const SizedBox(height: AppSpacing.section),
                const SectionHeader(title: 'Akademik'),
                ListGroup(children: [
                  ProfileMenuTile(
                    icon: Icons.school_outlined,
                    title: 'Transkrip',
                    tone: Tone.secondary,
                    subtitle: '${profile!['totalCredits'] ?? 0} SKS lulus · nilai per semester',
                    onTap: () => context.push('/transcript'),
                  ),
                ]),
                const SizedBox(height: AppSpacing.section),
                const SectionHeader(title: 'Keamanan'),
                // Satu grup: password, biometric, dan wajah.
                ListGroup(children: [
                  ProfileMenuTile(icon: Icons.lock_reset_rounded, title: 'Ganti Password', tone: Tone.gold, subtitle: 'Perbarui password akun Anda', onTap: () => context.push('/change-password')),
                  ProfileMenuTile(icon: Icons.history_rounded, title: 'Aktivitas akun', tone: Tone.gold, subtitle: 'Login dan aktivitas 90 hari terakhir', onTap: () => context.push('/activity')),
                  ProfileMenuTile(
                    icon: Icons.fingerprint_rounded,
                    title: 'Biometric',
                    subtitle: biometricSupported ? 'Masuk dengan Face Recognition perangkat' : 'Face Recognition tidak tersedia pada perangkat ini.',
                    trailing: biometricSupported
                        ? Switch(value: profile!['biometricEnabled'] == true, onChanged: biometricBusy ? null : (value) => _toggleBiometric())
                        : const SizedBox.shrink(),
                  ),
                  FaceEnrollmentSection(enrolled: profile!['faceEnrolled'] == true, onChanged: _load),
                ]),
                const SizedBox(height: AppSpacing.section),
                const SectionHeader(title: 'Riwayat Perubahan Password'),
                PasswordHistoryCard(histories: histories),
                const SizedBox(height: AppSpacing.section),
                SecondaryButton(label: 'Keluar', icon: Icons.logout_rounded, destructive: true, onPressed: _logout),
              ]),
            ),
  );
}
