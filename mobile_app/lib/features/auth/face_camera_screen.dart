import 'package:camera/camera.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/api_client.dart';
import '../../providers/auth_provider.dart';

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
      controller = CameraController(front, ResolutionPreset.medium, enableAudio: false);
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
    if (controller == null || !controller!.value.isInitialized || busy) return;
    setState(() => busy = true);
    try {
      final photo = await controller!.takePicture();
      final bytes = await photo.readAsBytes();
      if (!mounted) return;
      if (widget.mode == 'enroll') {
        await context.read<AuthProvider>().enrollFace(bytes);
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Wajah berhasil didaftarkan untuk demo lokal.')),
        );
        Navigator.of(context).pop(true);
      } else {
        final identifier = widget.identifier?.trim() ?? '';
        if (identifier.isEmpty) throw const FormatException('NIM/NIP wajib diisi');
        await context.read<AuthProvider>().loginWithFace(identifier, bytes);
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Wajah dikenali. Login berhasil.')),
        );
        Navigator.of(context).pop(true);
      }
    } on DioException catch (e) {
      if (mounted) {
        final data = e.response?.data;
        String? message;
        if (data is Map && data['error'] is Map) {
          message = data['error']['message']?.toString();
        }
        setState(() => error = message ?? ApiClient.mapError(e));
      }
    } on FormatException catch (e) {
      if (mounted) setState(() => error = e.message);
    } catch (_) {
      if (mounted) setState(() => error = 'Pemrosesan Face gagal. Gunakan password.');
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
    if (loading) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    if (error != null && controller == null) {
      return Scaffold(appBar: AppBar(title: const Text('Verifikasi Wajah')), body: Center(child: Text(error!)));
    }

    return Scaffold(
      appBar: AppBar(title: Text(widget.mode == 'enroll' ? 'Daftarkan Wajah' : 'Masuk dengan Wajah')),
      body: Column(children: [
        if (controller != null) Expanded(child: CameraPreview(controller!)),
        if (error != null) Padding(padding: const EdgeInsets.all(12), child: Text(error!, textAlign: TextAlign.center, style: const TextStyle(color: Color(0xFFDC2626)))),
        Padding(
          padding: const EdgeInsets.all(16),
          child: ElevatedButton(
            onPressed: busy ? null : _capture,
            child: Text(busy ? 'Memproses...' : 'Ambil Wajah'),
          ),
        ),
      ]),
    );
  }
}
