import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:local_auth/local_auth.dart';
import 'package:uuid/uuid.dart';

class BiometricService {
  final LocalAuthentication _localAuth = LocalAuthentication();
  final FlutterSecureStorage storage;

  BiometricService({FlutterSecureStorage? storage})
      : storage = storage ?? const FlutterSecureStorage();

  Future<String> getDeviceId() async {
    const key = 'bio_device_id';
    final existing = await storage.read(key: key);
    if (existing != null && existing.isNotEmpty) return existing;

    final deviceId = const Uuid().v4();
    await storage.write(key: key, value: deviceId);
    return deviceId;
  }

  Future<bool> supportsFace() async {
    if (!await _localAuth.isDeviceSupported()) return false;
    final types = await _localAuth.getAvailableBiometrics();
    return types.contains(BiometricType.face);
  }

  Future<bool> authenticate() async {
    if (!await supportsFace()) return false;
    return _localAuth.authenticate(
      localizedReason: 'Verifikasi wajah untuk masuk ke SISDIK',
      biometricOnly: true,
      persistAcrossBackgrounding: true,
    );
  }

  Future<void> saveToken(String identifier, String token) async {
    await storage.write(key: 'bio_token:$identifier', value: token);
    await storage.write(key: 'bio_last_identifier', value: identifier);
  }

  Future<String?> getLastToken() async {
    final identifier = await storage.read(key: 'bio_last_identifier');
    if (identifier == null) return null;
    return storage.read(key: 'bio_token:$identifier');
  }

  Future<String?> getLastIdentifier() async {
    return storage.read(key: 'bio_last_identifier');
  }

  Future<String?> getToken(String identifier) async {
    return storage.read(key: 'bio_token:$identifier');
  }

  Future<void> deleteToken(String identifier) async {
    await storage.delete(key: 'bio_token:$identifier');
    final lastIdentifier = await storage.read(key: 'bio_last_identifier');
    if (lastIdentifier == identifier) {
      await storage.delete(key: 'bio_last_identifier');
    }
  }

  Future<bool> isDeviceSupported() async => _localAuth.isDeviceSupported();
}
