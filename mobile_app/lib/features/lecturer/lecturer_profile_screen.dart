import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../../core/api_client.dart';
import '../../core/widgets/confirm_dialog.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/error_state.dart';
import '../../core/widgets/skeleton_box.dart';
import '../profile/profile_widgets.dart';
import '../../core/widgets/secondary_button.dart';
import '../../core/widgets/section_header.dart';
import '../../core/widgets/info_tile.dart';
import '../../core/widgets/app_card.dart';
import '../../core/theme/app_theme.dart';
import '../../providers/auth_provider.dart';
import '../../services/student_service.dart';
import '../../services/biometric_service.dart';
import '../auth/face_enrollment_section.dart';

class LecturerProfileScreen extends StatefulWidget {
  // Dapat diganti saat pengujian.
  final StudentService? service;
  final BiometricService? biometric;
  // Admin memakai layar yang sama dengan label berbeda.
  final String roleLabel;
  final String identifierLabel;
  const LecturerProfileScreen({
    super.key,
    this.service,
    this.biometric,
    this.roleLabel = 'Dosen',
    this.identifierLabel = 'NIP',
  });
  @override
  State<LecturerProfileScreen> createState() => _LecturerProfileScreenState();
}

class _LecturerProfileScreenState extends State<LecturerProfileScreen> {
  late final service = widget.service ?? StudentService();
  late final biometric = widget.biometric ?? BiometricService();
  bool loading = true;
  bool biometricBusy = false;
  bool biometricSupported = false;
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

  Future<void> _logout() async {
    final confirmed = await ConfirmDialog.show(context, title: 'Keluar', content: 'Apakah Anda yakin ingin keluar?', actionLabel: 'Keluar', destructive: true);
    if (confirmed && mounted) await context.read<AuthProvider>().logout();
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
          if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Verifikasi wajah dibatalkan.')));
          return;
        }
        if (!mounted) return;
        final result = await auth.enableBiometric(deviceId);
        await biometric.saveToken(identifier, result['token'].toString());
        profile = {...profile!, 'biometricEnabled': true};
      }
    } on DioException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(ApiClient.mapError(e))));
    } finally {
      if (mounted) setState(() => biometricBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Profil')),
    body: loading
      ? ListView(padding: const EdgeInsets.all(AppSpacing.lg), children: const [SkeletonCard(), SizedBox(height: AppSpacing.md), SkeletonCard()])
      : error != null
        ? ErrorState(message: error!, onRetry: _load)
        : profile == null
          ? const EmptyState(title: 'Profil tidak tersedia.', description: '')
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.sm, AppSpacing.lg, AppSpacing.xxl), children: [
                ProfileHeader(name: profile!['name']?.toString(), roleLabel: widget.roleLabel),
                const SizedBox(height: AppSpacing.xl),
                AppCard(child: InfoTile(label: widget.identifierLabel, value: (profile!['nip'] ?? profile!['identifier'] ?? '-').toString(), icon: Icons.badge_rounded)),
                const SizedBox(height: AppSpacing.xl),
                const SectionHeader(title: 'Keamanan'),
                AppCard(
                  padding: EdgeInsets.zero,
                  child: Column(children: [
                    ProfileMenuTile(icon: Icons.lock_reset_rounded, title: 'Ganti Password', subtitle: 'Perbarui password akun Anda', onTap: () => context.push('/change-password')),
                    const Divider(indent: AppSpacing.lg, endIndent: AppSpacing.lg),
                    ProfileMenuTile(
                      icon: Icons.fingerprint_rounded,
                      title: 'Biometric',
                      subtitle: biometricSupported ? 'Masuk dengan Face Recognition perangkat' : 'Face Recognition tidak tersedia pada perangkat ini.',
                      trailing: biometricSupported
                          ? Switch(value: profile!['biometricEnabled'] == true, onChanged: biometricBusy ? null : (value) => _toggleBiometric())
                          : const SizedBox.shrink(),
                    ),
                  ]),
                ),
                const SizedBox(height: AppSpacing.lg),
                AppCard(child: FaceEnrollmentSection(enrolled: profile!['faceEnrolled'] == true, onChanged: _load)),
                const SizedBox(height: AppSpacing.xl),
                const SectionHeader(title: 'Riwayat Perubahan Password'),
                PasswordHistoryCard(histories: histories),
                const SizedBox(height: AppSpacing.xl),
                SecondaryButton(label: 'Keluar', icon: Icons.logout_rounded, destructive: true, onPressed: _logout),
              ]),
            ),
  );
}
