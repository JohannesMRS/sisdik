import 'package:camera/camera.dart';
import 'package:dio/dio.dart';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../../core/api_client.dart';
import '../../core/widgets/step_dots.dart';
import '../../core/widgets/status_text.dart';
import '../../core/widgets/primary_button.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/theme/app_theme.dart';
import '../../providers/auth_provider.dart';
import '../../services/attendance_service.dart';

const faceEnrollmentPrompts = <String>[
  'Lihat lurus ke kamera',
  'Toleh sedikit ke kiri',
  'Toleh sedikit ke kanan',
  'Dongakkan wajah sedikit',
  'Tundukkan wajah sedikit',
];

/// Kode error login wajah yang membuat alur liveness diulang dari foto lurus.
const faceLoginRetryCodes = {
  'FACE_INVALID',
  'FACE_LIVENESS_FAILED',
  'FACE_CHALLENGE_INVALID',
  'FACE_RECOGNITION_FAILED',
};

/// Teks instruksi toleh untuk arah tantangan dari server.
String faceTurnPrompt(String? direction) => direction == 'left'
    ? 'Toleh sedikit ke KIRI Anda'
    : 'Toleh sedikit ke KANAN Anda';

class FaceCameraScreen extends StatefulWidget {
  final String mode;
  final String? identifier;

  const FaceCameraScreen({super.key, required this.mode, this.identifier});

  @override
  State<FaceCameraScreen> createState() => _FaceCameraScreenState();
}

class _FaceCameraScreenState extends State<FaceCameraScreen> {
  CameraController? controller;
  bool loading = true;
  bool busy = false;
  String? error;
  final List<List<int>> enrollmentSamples = [];
  // Login: foto lurus lebih dulu, lalu foto menoleh sesuai tantangan server.
  List<int>? loginFrontPhoto;
  Map<String, dynamic>? loginChallenge;

  void _resetLoginLiveness() {
    loginFrontPhoto = null;
    loginChallenge = null;
  }

  @override
  void initState() {
    super.initState();
    _initCamera();
  }

  Future<void> _initCamera() async {
    try {
      final cameras = await availableCameras();
      final front = cameras.firstWhere(
        (camera) => camera.lensDirection == CameraLensDirection.front,
        orElse: () => cameras.first,
      );
      controller = CameraController(
        front,
        ResolutionPreset.medium,
        enableAudio: false,
      );
      await controller!.initialize();
      if (mounted) setState(() => loading = false);
    } catch (_) {
      if (mounted) {
        setState(() {
          loading = false;
          error = 'Kamera tidak dapat dibuka.';
        });
      }
    }
  }

  Future<void> _capture() async {
    if (controller == null || !controller!.value.isInitialized || busy) {
      return;
    }
    setState(() => busy = true);
    try {
      if (widget.mode == 'enroll' &&
          enrollmentSamples.length == faceEnrollmentPrompts.length) {
        await context.read<AuthProvider>().enrollFace(enrollmentSamples);
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Pendaftaran wajah dengan 5 variasi berhasil.'),
          ),
        );
        Navigator.of(context).pop(true);
        return;
      }

      final photo = await controller!.takePicture();
      late final List<int> bytes;
      try {
        bytes = await photo.readAsBytes();
      } finally {
        try {
          await File(photo.path).delete();
        } on FileSystemException {
          // Foto sementara akan dibersihkan oleh plugin jika sudah tidak tersedia.
        }
      }
      if (!mounted) {
        return;
      }
      if (widget.mode == 'enroll') {
        setState(() {
          enrollmentSamples.add(bytes);
          error = null;
        });
      } else if (widget.mode == 'capture') {
        // Presensi: ambil foto lurus + menoleh, lalu kembalikan ke pemanggil (server memverifikasi).
        if (loginFrontPhoto == null) {
          final challenge = await context.read<AuthProvider>().createFaceChallenge();
          if (!mounted) return;
          setState(() { loginFrontPhoto = bytes; loginChallenge = challenge; error = null; });
          return;
        }
        Navigator.of(context).pop(FaceCapture(
          challengeId: loginChallenge!['challengeId'].toString(),
          selfie: loginFrontPhoto!,
          selfieTurn: bytes,
        ));
        return;
      } else {
        final identifier = widget.identifier?.trim() ?? '';
        if (identifier.isEmpty) {
          throw const FormatException('NIM/NIP wajib diisi');
        }
        final auth = context.read<AuthProvider>();
        if (loginFrontPhoto == null) {
          // Langkah 1 selesai: arah toleh baru diminta setelah foto lurus agar tidak bisa disiapkan lebih dulu.
          final challenge = await auth.createFaceChallenge();
          if (!mounted) return;
          setState(() {
            loginFrontPhoto = bytes;
            loginChallenge = challenge;
            error = null;
          });
          return;
        }
        await auth.loginWithFace(
          identifier,
          loginChallenge!['challengeId'].toString(),
          loginFrontPhoto!,
          bytes,
        );
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Wajah dikenali. Login berhasil.')),
        );
        // Ganti seluruh stack agar halaman login yang membuka kamera tidak muncul lagi.
        context.go('/home');
      }
    } on DioException catch (e) {
      if (mounted) {
        final data = e.response?.data;
        String? message;
        if (data is Map && data['error'] is Map) {
          message = data['error']['message']?.toString();
          final code = data['error']['code']?.toString();
          if (widget.mode == 'enroll' && code == 'FACE_RECOGNITION_FAILED') {
            enrollmentSamples.clear();
            message =
                '${message ?? 'Wajah tidak dapat diproses.'} Ulangi lima sampel dengan wajah menghadap kamera dan pencahayaan cukup.';
          }
          if (widget.mode != 'enroll' && faceLoginRetryCodes.contains(code)) {
            message =
                '${message ?? 'Verifikasi gagal.'} Mulai lagi dari foto lurus, atau gunakan password.';
          }
        }
        setState(() {
          // Tantangan sudah terpakai/hangus di server; mulai lagi dengan tantangan baru.
          if (widget.mode != 'enroll') _resetLoginLiveness();
          error = message ?? ApiClient.mapError(e);
        });
      }
    } on FormatException catch (e) {
      if (mounted) {
        setState(() => error = e.message);
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _resetLoginLiveness();
          error = 'Pemrosesan Face gagal. Gunakan password.';
        });
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  void dispose() {
    controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (error != null && controller == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Verifikasi Wajah')),
        body: EmptyState(icon: Icons.no_photography_rounded, title: 'Kamera tidak tersedia', description: error!),
      );
    }

    final enroll = widget.mode == 'enroll';
    final totalSteps = enroll ? faceEnrollmentPrompts.length : 2;
    final currentStep = enroll
        ? enrollmentSamples.length.clamp(0, faceEnrollmentPrompts.length - 1)
        : (loginFrontPhoto == null ? 0 : 1);
    final instruction = enroll
        ? (enrollmentSamples.length < faceEnrollmentPrompts.length
              ? faceEnrollmentPrompts[enrollmentSamples.length]
              : 'Sampel lengkap. Tekan tombol untuk menyimpan pendaftaran.')
        : (loginFrontPhoto == null ? 'Lihat lurus ke kamera' : faceTurnPrompt(loginChallenge?['direction']?.toString()));
    final hint = enroll
        ? 'Ikuti arahan dengan gerakan kecil dan pastikan wajah terlihat jelas.'
        : 'Cek keaslian: ikuti arahan dengan gerakan kecil dalam 60 detik.';
    final stepLabel = enroll
        ? 'Langkah ${enrollmentSamples.length + 1} dari ${faceEnrollmentPrompts.length}'
        : 'Langkah ${loginFrontPhoto == null ? 1 : 2} dari 2';
    final buttonLabel = busy
        ? (enroll && enrollmentSamples.length == faceEnrollmentPrompts.length ? 'Menyimpan...' : 'Memproses...')
        : enroll
        ? (enrollmentSamples.length == faceEnrollmentPrompts.length ? 'Simpan 5 Sampel Wajah' : 'Ambil Sampel ${enrollmentSamples.length + 1}')
        : (loginFrontPhoto == null ? 'Ambil Foto Lurus' : 'Ambil Foto Menoleh');

    return Scaffold(
      appBar: AppBar(title: Text(enroll ? 'Daftarkan Wajah' : widget.mode == 'capture' ? 'Verifikasi Wajah' : 'Masuk dengan Wajah')),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(AppSpacing.s16, 0, AppSpacing.s16, AppSpacing.s16),
          child: Column(
            children: [
              StepDots(total: totalSteps, current: currentStep),
              const SizedBox(height: AppSpacing.s8),
              Text(stepLabel, style: AppText.caption),
              const SizedBox(height: AppSpacing.s4),
              Text(instruction, textAlign: TextAlign.center, style: AppText.heading),
              const SizedBox(height: AppSpacing.s4),
              Text(hint, textAlign: TextAlign.center, style: AppText.caption),
              const SizedBox(height: AppSpacing.s12),
              if (controller != null)
                Expanded(
                  child: Center(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(AppRadius.lg),
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          CameraPreview(controller!),
                          // Bingkai oval panduan posisi wajah.
                          Positioned.fill(child: IgnorePointer(child: CustomPaint(painter: _FaceGuidePainter()))),
                        ],
                      ),
                    ),
                  ),
                ),
              if (error != null) ...[
                const SizedBox(height: AppSpacing.s12),
                StatusText(text: error!, icon: Icons.error_outline_rounded, color: AppColors.danger),
              ],
              const SizedBox(height: AppSpacing.s12),
              PrimaryButton(
                label: buttonLabel,
                icon: enroll && enrollmentSamples.length == faceEnrollmentPrompts.length ? Icons.save_rounded : Icons.photo_camera_rounded,
                loading: busy,
                onPressed: busy ? null : _capture,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Menggelapkan area di luar oval dan menggambar garis oval biru sebagai panduan wajah.
class _FaceGuidePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final oval = Rect.fromCenter(center: size.center(Offset.zero), width: size.width * 0.62, height: size.height * 0.62);
    final shade = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(Offset.zero & size)
      ..addOval(oval);
    canvas.drawPath(shade, Paint()..color = AppColors.ink.withValues(alpha: 0.4));
    canvas.drawOval(oval, Paint()..color = AppColors.navy..style = PaintingStyle.stroke..strokeWidth = 2);
  }

  @override
  bool shouldRepaint(_FaceGuidePainter oldDelegate) => false;
}
