import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_app/features/profile/profile_photo_sheet.dart';
import 'package:mobile_app/providers/auth_provider.dart';

class RecordingAuth extends AuthProvider {
  final uploads = <String>[];
  @override
  Future<void> uploadPhoto(List<int> bytes, String filename) async => uploads.add('$filename:${bytes.length}');
}

void main() {
  tearDown(() => ProfilePhotoSheet.cropper = ProfilePhotoSheet.defaultCropper);

  testWidgets('Crop dibatalkan: tidak ada unggahan dan tidak ada pesan', (tester) async {
    final auth = RecordingAuth();
    ProfilePhotoSheet.cropper = (_) async => null;
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: SizedBox())));
    final messenger = ScaffoldMessenger.of(tester.element(find.byType(Scaffold)));
    await ProfilePhotoSheet.cropAndUpload(auth, messenger, '/tmp/foto.jpg');
    await tester.pump();
    expect(auth.uploads, isEmpty);
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets('Hasil crop diunggah sebagai JPEG lalu muncul pesan', (tester) async {
    final auth = RecordingAuth();
    ProfilePhotoSheet.cropper = (_) async => Uint8List.fromList([1, 2, 3]);
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: SizedBox())));
    final messenger = ScaffoldMessenger.of(tester.element(find.byType(Scaffold)));
    await ProfilePhotoSheet.cropAndUpload(auth, messenger, '/tmp/foto.png');
    await tester.pump();
    expect(auth.uploads, ['profile.jpg:3']);
    expect(find.text('Foto profil diperbarui.'), findsOneWidget);
  });
}
