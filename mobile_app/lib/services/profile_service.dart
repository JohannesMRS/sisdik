import '../core/api_client.dart';

/// Fase 4B: profil diperluas, profil pengguna lain, dan log aktivitas akun.
class ProfileService {
  /// Body hanya `bio`, `email`, `phone`; string kosong = hapus. Mengembalikan nilai tersimpan (WA ter-normalisasi).
  Future<Map<String, dynamic>> updateMyProfile(Map<String, dynamic> body) async =>
    Map<String, dynamic>.from((await ApiClient.dio.patch('/me/profile', data: body)).data['data'] as Map);

  /// Profil publik; `email`/`phone` hanya ada bila peminta berhak melihat kontak.
  Future<Map<String, dynamic>> getUserProfile(String id) async =>
    Map<String, dynamic>.from((await ApiClient.dio.get('/users/$id/profile')).data['data'] as Map);

  /// {items: [{id, action, label, createdAt, ipAddress, summary}], nextCursor}.
  Future<Map<String, dynamic>> myActivity({String? cursor}) async => Map<String, dynamic>.from((await ApiClient.dio.get(
    '/me/activity', queryParameters: {'limit': 20, 'cursor': ?cursor},
  )).data['data'] as Map);
}
