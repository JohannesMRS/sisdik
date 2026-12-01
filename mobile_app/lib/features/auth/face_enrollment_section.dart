import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../../core/api_client.dart';
import '../../core/widgets/confirm_dialog.dart';
import '../../providers/auth_provider.dart';

const faceDeleteConfirmText =
    'Data wajah akan dihapus. Login dengan wajah tidak bisa digunakan sampai Anda mendaftar ulang.';

/// Bagian Profil untuk Face kamera lokal (B3): status, daftar/daftar ulang, dan hapus data wajah.
class FaceEnrollmentSection extends StatefulWidget {
  final bool enrolled;
  // Dipanggil setelah data wajah berubah agar Profil memuat ulang status dari server.
  final VoidCallback onChanged;

  const FaceEnrollmentSection({
    super.key,
    required this.enrolled,
    required this.onChanged,
  });

  @override
  State<FaceEnrollmentSection> createState() => _FaceEnrollmentSectionState();
}

class _FaceEnrollmentSectionState extends State<FaceEnrollmentSection> {
  bool busy = false;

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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(widget.enrolled ? 'Wajah terdaftar' : 'Wajah belum terdaftar'),
        const SizedBox(height: 4),
        const Text(
          'Face kamera demo lokal, bukan Face Unlock bawaan Android.',
          style: TextStyle(color: Color(0xFF64748B), fontSize: 12),
        ),
        const SizedBox(height: 8),
        OutlinedButton(
          onPressed: busy ? null : _enroll,
          child: Text(
            widget.enrolled ? 'Daftarkan Ulang Wajah' : 'Daftarkan Wajah',
          ),
        ),
        if (widget.enrolled) ...[
          const SizedBox(height: 8),
          OutlinedButton(
            onPressed: busy ? null : _delete,
            style: OutlinedButton.styleFrom(
              foregroundColor: const Color(0xFFDC2626),
            ),
            child: Text(busy ? 'Menghapus...' : 'Hapus Data Wajah'),
          ),
        ],
      ],
    );
  }
}
