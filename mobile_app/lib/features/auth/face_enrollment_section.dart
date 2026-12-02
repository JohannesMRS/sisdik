import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../../core/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/confirm_dialog.dart';
import '../../core/widgets/secondary_button.dart';
import '../../core/widgets/status_text.dart';
import '../../providers/auth_provider.dart';

const faceServiceOfflineText =
    'Layanan wajah sedang offline. Pendaftaran wajah belum bisa dilakukan.';

const faceDeleteConfirmText =
    'Data wajah akan dihapus. Login dengan wajah tidak bisa digunakan sampai Anda mendaftar ulang.';

/// Bagian Profil untuk Face kamera lokal (B3): status, daftar/daftar ulang, dan hapus data wajah.
class FaceEnrollmentSection extends StatefulWidget {
  final bool enrolled;
  // Dipanggil setelah data wajah berubah agar Profil memuat ulang status dari server.
  final VoidCallback onChanged;
  // Dapat diganti saat pengujian; default memakai AuthProvider.
  final Future<bool> Function()? checkAvailability;

  const FaceEnrollmentSection({
    super.key,
    required this.enrolled,
    required this.onChanged,
    this.checkAvailability,
  });

  @override
  State<FaceEnrollmentSection> createState() => _FaceEnrollmentSectionState();
}

class _FaceEnrollmentSectionState extends State<FaceEnrollmentSection> {
  bool busy = false;
  // null = masih memeriksa status face service.
  bool? serviceAvailable;

  @override
  void initState() {
    super.initState();
    _checkService();
  }

  Future<void> _checkService() async {
    final check =
        widget.checkAvailability ??
        context.read<AuthProvider>().isFaceServiceAvailable;
    final available = await check();
    if (mounted) setState(() => serviceAvailable = available);
  }

  Future<void> _enroll() async {
    final saved = await context.push<bool>('/face?mode=enroll');
    if (saved == true) widget.onChanged();
  }

  Future<void> _delete() async {
    final confirmed = await ConfirmDialog.show(
      context,
      title: 'Hapus Data Wajah',
      content: faceDeleteConfirmText,
      actionLabel: 'Hapus',
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    setState(() => busy = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await context.read<AuthProvider>().disableFace();
      messenger.showSnackBar(
        const SnackBar(content: Text('Data wajah berhasil dihapus.')),
      );
      widget.onChanged();
    } on DioException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(ApiClient.mapError(e))));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      // Dirender sebagai baris di grup Keamanan pada Profil.
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s16, vertical: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(children: [
            Icon(
              widget.enrolled ? Icons.verified_user_rounded : Icons.face_retouching_natural_outlined,
              size: 20,
              color: widget.enrolled ? AppColors.success : AppColors.inkMuted,
            ),
            const SizedBox(width: AppSpacing.s12),
            Expanded(child: Text(widget.enrolled ? 'Wajah terdaftar' : 'Wajah belum terdaftar', style: AppText.bodyMedium)),
          ]),
          const SizedBox(height: AppSpacing.s4),
          const Padding(
            padding: EdgeInsets.only(left: 32),
            child: Text('Face kamera demo lokal, bukan Face Unlock bawaan Android.', style: AppText.caption),
          ),
          const SizedBox(height: AppSpacing.s12),
          // Aksi sejajar dengan teks (melewati kolom ikon 20 + jarak 12).
          Padding(
            padding: const EdgeInsets.only(left: 32),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (serviceAvailable == null)
                const Text('Memeriksa layanan wajah...', style: AppText.caption)
              else if (serviceAvailable == true)
                SecondaryButton(
                  label: widget.enrolled ? 'Daftarkan Ulang Wajah' : 'Daftarkan Wajah',
                  onPressed: busy ? null : _enroll,
                )
              else ...[
                const StatusText(text: faceServiceOfflineText, icon: Icons.cloud_off_rounded, color: AppColors.inkMuted),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton(
                    onPressed: () {
                      setState(() => serviceAvailable = null);
                      _checkService();
                    },
                    style: TextButton.styleFrom(padding: EdgeInsets.zero),
                    child: const Text('Periksa Lagi'),
                  ),
                ),
              ],
              // Hapus tetap tersedia walau face service offline karena hanya mengubah database.
              if (widget.enrolled) ...[
                const SizedBox(height: AppSpacing.s8),
                SecondaryButton(
                  label: busy ? 'Menghapus...' : 'Hapus Data Wajah',
                  destructive: true,
                  onPressed: busy ? null : _delete,
                ),
              ],
            ]),
          ),
        ],
      ),
    );
  }
}
