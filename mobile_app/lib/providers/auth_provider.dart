import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:dio/dio.dart';
import '../core/api_client.dart';

enum AuthStatus { unknown, unauthenticated, mustChangePassword, authenticated }

class AuthProvider extends ChangeNotifier {
  final FlutterSecureStorage storage;
  AuthStatus status = AuthStatus.unknown;
  Map<String, dynamic>? user;
  // Foto profil milik pengguna yang login, hanya di memori (tidak disimpan ke perangkat).
  Uint8List? photoBytes;

  /// Admin jurusan (atau bukan admin bercakupan prodi). Admin prodi hanya mengelola prodinya.
  bool get isDepartmentAdmin => (user?['adminScope'] as Map?)?['scope'] != 'study_program';

  /// Prodi milik admin prodi; null untuk admin jurusan.
  Map<String, dynamic>? get adminStudyProgram {
    final program = (user?['adminScope'] as Map?)?['studyProgram'];
    return program is Map ? Map<String, dynamic>.from(program) : null;
  }

  AuthProvider({FlutterSecureStorage? storage})
    : storage = storage ?? const FlutterSecureStorage();

  Future<void> initialize() async {
    final token = await storage.read(key: 'auth_token');
    if (token == null) {
      status = AuthStatus.unauthenticated;
      notifyListeners();
      return;
    }

    try {
      final response = await ApiClient.dio
          .get(
            '/me',
            options: Options(headers: {'Authorization': 'Bearer $token'}),
          )
          .timeout(const Duration(seconds: 5));
      user = Map<String, dynamic>.from(response.data['data']);
      status = user?['mustChangePassword'] == true
          ? AuthStatus.mustChangePassword
          : AuthStatus.authenticated;
      _loadPhotoIfReady();
    } on DioException catch (error) {
      if (error.response?.statusCode == 401) {
        await storage.delete(key: 'auth_token');
        status = AuthStatus.unauthenticated;
      } else {
        status = AuthStatus.unauthenticated;
      }
    } catch (_) {
      status = AuthStatus.unauthenticated;
    }
    notifyListeners();
  }

  Future<void> login(String identifier, String password) async {
    final response = await ApiClient.dio.post(
      '/auth/login',
      data: {'identifier': identifier, 'password': password},
    );
    final data = Map<String, dynamic>.from(response.data['data']);
    await storage.write(key: 'auth_token', value: data['token']);
    await storage.write(key: 'bio_last_identifier', value: identifier);
    user = Map<String, dynamic>.from(data['user']);
    status = user?['mustChangePassword'] == true
        ? AuthStatus.mustChangePassword
        : AuthStatus.authenticated;
    notifyListeners();
    _loadPhotoIfReady();
  }

  Future<void> changePassword(
    String currentPassword,
    String newPassword,
    String confirmPassword,
  ) async {
    final token = await storage.read(key: 'auth_token');
    await ApiClient.dio.post(
      '/auth/change-password',
      data: {
        'currentPassword': currentPassword,
        'newPassword': newPassword,
        'confirmPassword': confirmPassword,
      },
      options: Options(headers: {'Authorization': 'Bearer $token'}),
    );
    await storage.delete(key: 'auth_token');
    user = null;
    photoBytes = null;
    status = AuthStatus.unauthenticated;
    notifyListeners();
  }

  Future<void> logout() async {
    final token = await storage.read(key: 'auth_token');
    if (token != null) {
      await ApiClient.dio.post(
        '/auth/logout',
        options: Options(headers: {'Authorization': 'Bearer $token'}),
      );
    }
    await storage.delete(key: 'auth_token');
    user = null;
    photoBytes = null;
    status = AuthStatus.unauthenticated;
    notifyListeners();
  }

  Future<void> endSession() async {
    await storage.delete(key: 'auth_token');
    user = null;
    photoBytes = null;
    status = AuthStatus.unauthenticated;
    notifyListeners();
  }

  Future<void> expireSession() async {
    await storage.delete(key: 'auth_token');
    status = AuthStatus.unauthenticated;
    user = null;
    photoBytes = null;
    notifyListeners();
  }

  Future<void> loginWithBiometric(
    String identifier,
    String deviceId,
    String biometricToken,
  ) async {
    final response = await ApiClient.dio.post(
      '/auth/biometric/login',
      data: {
        'identifier': identifier,
        'deviceId': deviceId,
        'token': biometricToken,
      },
    );
    final data = Map<String, dynamic>.from(response.data['data']);
    await storage.write(key: 'auth_token', value: data['token']);
    await storage.write(key: 'bio_last_identifier', value: identifier);
    user = Map<String, dynamic>.from(data['user']);
    status = user?['mustChangePassword'] == true
        ? AuthStatus.mustChangePassword
        : AuthStatus.authenticated;
    notifyListeners();
    _loadPhotoIfReady();
  }

  Future<Map<String, dynamic>> enableBiometric(String deviceId) async {
    final token = await storage.read(key: 'auth_token');
    final response = await ApiClient.dio.post(
      '/auth/biometric/enable',
      data: {'deviceId': deviceId},
      options: Options(headers: {'Authorization': 'Bearer $token'}),
    );
    return Map<String, dynamic>.from(response.data['data']);
  }

  Future<void> disableBiometric(String deviceId) async {
    final token = await storage.read(key: 'auth_token');
    await ApiClient.dio.delete(
      '/auth/biometric',
      data: {'deviceId': deviceId},
      options: Options(headers: {'Authorization': 'Bearer $token'}),
    );
  }

  Future<void> enrollFace(List<List<int>> selfieSamples) async {
    final token = await storage.read(key: 'auth_token');
    final formData = FormData();
    for (var index = 0; index < selfieSamples.length; index++) {
      formData.files.add(
        MapEntry(
          'selfies',
          MultipartFile.fromBytes(
            selfieSamples[index],
            filename: 'pose-$index.jpg',
          ),
        ),
      );
    }
    await ApiClient.dio.post(
      '/auth/face/enroll',
      data: formData,
      options: Options(headers: {'Authorization': 'Bearer $token'}),
    );
  }

  Future<void> disableFace() async {
    final token = await storage.read(key: 'auth_token');
    await ApiClient.dio.delete(
      '/auth/face',
      options: Options(headers: {'Authorization': 'Bearer $token'}),
    );
  }

  /// Cek apakah face service lokal online; gagal jaringan dianggap offline.
  Future<bool> isFaceServiceAvailable() async {
    try {
      final response = await ApiClient.dio.get('/auth/face/status');
      return response.data['data']?['available'] == true;
    } on DioException {
      return false;
    }
  }

  /// Perbarui data pengguna dari `GET /me` (mis. IPK/prodi diubah admin) tanpa mengubah status login.
  void applyProfile(Map<String, dynamic> profile) {
    if (user == null) return;
    user = {...user!, ...profile};
    notifyListeners();
  }

  // Endpoint foto memerlukan password sudah diganti; muat di latar belakang tanpa menahan login.
  void _loadPhotoIfReady() {
    if (status == AuthStatus.authenticated) loadPhoto();
  }

  /// Ambil foto profil sendiri; 404 (belum ada/file hilang) atau gagal jaringan → tanpa foto.
  Future<void> loadPhoto() async {
    try {
      final response = await ApiClient.dio.get<List<int>>(
        '/me/photo',
        options: Options(responseType: ResponseType.bytes),
      );
      photoBytes = Uint8List.fromList(response.data ?? const []);
    } on DioException {
      photoBytes = null;
    }
    notifyListeners();
  }

  /// Unggah/ganti foto; server memotong 512x512 dan membuang metadata.
  Future<void> uploadPhoto(List<int> bytes, String filename) async {
    final lower = filename.toLowerCase();
    final contentType = lower.endsWith('.png') ? DioMediaType('image', 'png') : DioMediaType('image', 'jpeg');
    final response = await ApiClient.dio.put(
      '/me/photo',
      data: FormData.fromMap({'photo': MultipartFile.fromBytes(bytes, filename: filename, contentType: contentType)}),
    );
    _applyPhotoStatus(response.data['data']);
    await loadPhoto();
  }

  Future<void> deletePhoto() async {
    final response = await ApiClient.dio.delete('/me/photo');
    _applyPhotoStatus(response.data['data']);
    photoBytes = null;
    notifyListeners();
  }

  void _applyPhotoStatus(Object? data) {
    if (data is Map && user != null) {
      user = {...user!, 'hasPhoto': data['hasPhoto'] == true, 'photoUpdatedAt': data['photoUpdatedAt']};
    }
  }

  /// Minta tantangan liveness sekali pakai: arah toleh acak dari server.
  Future<Map<String, dynamic>> createFaceChallenge() async {
    final response = await ApiClient.dio.post('/auth/face/challenge');
    return Map<String, dynamic>.from(response.data['data']);
  }

  Future<void> loginWithFace(
    String identifier,
    String challengeId,
    List<int> frontBytes,
    List<int> turnBytes,
  ) async {
    final formData = FormData.fromMap({
      'identifier': identifier,
      'challengeId': challengeId,
      'selfie': MultipartFile.fromBytes(frontBytes, filename: 'selfie.jpg'),
      'selfieTurn': MultipartFile.fromBytes(
        turnBytes,
        filename: 'selfie-turn.jpg',
      ),
    });
    final response = await ApiClient.dio.post(
      '/auth/face/verify',
      data: formData,
    );
    final data = Map<String, dynamic>.from(response.data['data']);
    await storage.write(key: 'auth_token', value: data['token']);
    await storage.write(key: 'bio_last_identifier', value: identifier);
    user = Map<String, dynamic>.from(data['user']);
    status = user?['mustChangePassword'] == true
        ? AuthStatus.mustChangePassword
        : AuthStatus.authenticated;
    notifyListeners();
    _loadPhotoIfReady();
  }
}
