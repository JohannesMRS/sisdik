import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:image_cropper/image_cropper.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import '../../core/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_bottom_sheet.dart';
import '../../core/widgets/confirm_dialog.dart';
import '../../providers/auth_provider.dart';

/// Bottom sheet ganti/hapus foto profil. Validasi dan pemrosesan tetap di server.
/// Memotong foto di [path]; null bila pengguna membatalkan.
typedef PhotoCropper = Future<Uint8List?> Function(String path);

class ProfilePhotoSheet {
  ProfilePhotoSheet._();

  /// Layar crop native (uCrop): geser, cubit untuk perbesar/perkecil, bingkai lingkaran 1:1.
  static Future<Uint8List?> defaultCropper(String path) async {
    final cropped = await ImageCropper().cropImage(
      sourcePath: path,
      aspectRatio: const CropAspectRatio(ratioX: 1, ratioY: 1),
      maxWidth: 1024,
      maxHeight: 1024,
      compressFormat: ImageCompressFormat.jpg,
      compressQuality: 90,
      uiSettings: [
        AndroidUiSettings(
          toolbarTitle: 'Sesuaikan foto',
          toolbarColor: AppColors.surface,
          toolbarWidgetColor: AppColors.ink,
          statusBarLight: true,
          backgroundColor: AppColors.ink,
          activeControlsWidgetColor: AppColors.primary,
          cropStyle: CropStyle.circle,
          lockAspectRatio: true,
          hideBottomControls: false,
          aspectRatioPresets: const [CropAspectRatioPreset.square],
        ),
        IOSUiSettings(title: 'Sesuaikan foto', cropStyle: CropStyle.circle, aspectRatioLockEnabled: true, resetAspectRatioEnabled: false),
      ],
    );
    return cropped == null ? null : await cropped.readAsBytes();
  }

  /// Dapat diganti saat pengujian.
  static PhotoCropper cropper = defaultCropper;

  /// Potong lalu unggah. Batal crop = tidak ada unggahan dan tidak ada pesan.
  static Future<void> cropAndUpload(AuthProvider auth, ScaffoldMessengerState messenger, String path) async {
    final bytes = await cropper(path);
    if (bytes == null) return;
    await auth.uploadPhoto(bytes, 'profile.jpg');
    messenger.showSnackBar(const SnackBar(content: Text('Foto profil diperbarui.')));
  }

  static Future<void> show(BuildContext context) {
    final auth = context.read<AuthProvider>();
    final hasPhoto = auth.photoBytes != null;
    return AppBottomSheet.show<void>(
      context,
      title: 'Foto profil',
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _option(context, Icons.photo_camera_rounded, 'Ambil foto', () => _pick(context, auth, ImageSource.camera)),
          _option(context, Icons.photo_library_rounded, 'Pilih dari galeri', () => _pick(context, auth, ImageSource.gallery)),
          if (hasPhoto) _option(context, Icons.delete_outline_rounded, 'Hapus foto', () => _delete(context, auth), destructive: true),
        ],
      ),
    );
  }

  static Widget _option(BuildContext context, IconData icon, String label, Future<void> Function() action, {bool destructive = false}) {
    final color = destructive ? AppColors.danger : AppColors.ink;
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.gutter),
      minTileHeight: 56,
      leading: Icon(icon, size: 20, color: destructive ? AppColors.danger : AppColors.inkMuted),
      title: Text(label, style: AppText.bodyMedium.copyWith(color: color)),
      onTap: () async {
        Navigator.of(context).pop();
        await action();
      },
    );
  }

  static Future<void> _pick(BuildContext context, AuthProvider auth, ImageSource source) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      // Batas dimensi hanya untuk menghemat kiriman; server tetap memvalidasi dan memotong 512x512.
      final picked = await ImagePicker().pickImage(source: source, maxWidth: 2048, maxHeight: 2048, imageQuality: 90);
      if (picked == null) return;
      await cropAndUpload(auth, messenger, picked.path);
    } on DioException catch (error) {
      messenger.showSnackBar(SnackBar(content: Text(ApiClient.mapError(error))));
    } catch (_) {
      messenger.showSnackBar(const SnackBar(content: Text('Foto tidak dapat diproses. Coba foto lain.')));
    }
  }

  static Future<void> _delete(BuildContext context, AuthProvider auth) async {
    final messenger = ScaffoldMessenger.of(context);
    final confirmed = await ConfirmDialog.show(
      context,
      title: 'Hapus foto profil',
      content: 'Foto profil akan dihapus dan diganti inisial nama Anda.',
      actionLabel: 'Hapus',
      destructive: true,
    );
    if (!confirmed) return;
    try {
      await auth.deletePhoto();
      messenger.showSnackBar(const SnackBar(content: Text('Foto profil dihapus.')));
    } on DioException catch (error) {
      messenger.showSnackBar(SnackBar(content: Text(ApiClient.mapError(error))));
    }
  }
}
