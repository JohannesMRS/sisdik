import 'package:camera/camera.dart';
import 'package:dio/dio.dart';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../../core/api_client.dart';
import '../../providers/auth_provider.dart';

const faceEnrollmentPrompts = <String>[
  'Lihat lurus ke kamera',
  'Toleh sedikit ke kiri',
  'Toleh sedikit ke kanan',
  'Dongakkan wajah sedikit',
  'Tundukkan wajah sedikit',
];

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
      } else {
        final identifier = widget.identifier?.trim() ?? '';
        if (identifier.isEmpty) {
          throw const FormatException('NIM/NIP wajib diisi');
        }
        await context.read<AuthProvider>().loginWithFace(identifier, bytes);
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
        }
        setState(() => error = message ?? ApiClient.mapError(e));
      }
    } on FormatException catch (e) {
      if (mounted) {
        setState(() => error = e.message);
      }
    } catch (_) {
      if (mounted) {
        setState(() => error = 'Pemrosesan Face gagal. Gunakan password.');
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
        body: Center(child: Text(error!)),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.mode == 'enroll' ? 'Daftarkan Wajah' : 'Masuk dengan Wajah',
        ),
      ),
      body: Column(
        children: [
          if (widget.mode == 'enroll')
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  Text(
                    'Langkah ${enrollmentSamples.length + 1} dari ${faceEnrollmentPrompts.length}',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    enrollmentSamples.length < faceEnrollmentPrompts.length
                        ? faceEnrollmentPrompts[enrollmentSamples.length]
                        : 'Sampel lengkap. Tekan tombol untuk menyimpan pendaftaran.',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Ikuti arahan dengan gerakan kecil dan pastikan wajah terlihat jelas.',
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          if (controller != null)
            Expanded(child: Center(child: CameraPreview(controller!))),
          if (error != null)
            Padding(
              padding: const EdgeInsets.all(12),
              child: Text(
                error!,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Color(0xFFDC2626)),
              ),
            ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: ElevatedButton(
              onPressed: busy ? null : _capture,
              child: Text(
                busy
                    ? (widget.mode == 'enroll' &&
                              enrollmentSamples.length ==
                                  faceEnrollmentPrompts.length
                          ? 'Menyimpan...'
                          : 'Memproses...')
                    : widget.mode == 'enroll'
                    ? enrollmentSamples.length == faceEnrollmentPrompts.length
                          ? 'Simpan 5 Sampel Wajah'
                          : 'Ambil Sampel ${enrollmentSamples.length + 1}'
                    : 'Ambil Wajah',
              ),
            ),
          ),
        ],
      ),
    );
  }
}
