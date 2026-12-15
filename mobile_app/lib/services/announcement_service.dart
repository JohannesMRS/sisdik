import '../core/api_client.dart';

/// Pengumuman bersasaran (Fase 4A).
class AnnouncementService {
  Map<String, dynamic> _map(dynamic response) => Map<String, dynamic>.from(response.data['data'] as Map);

  /// Untuk saya: {items, page, hasMore}.
  Future<Map<String, dynamic>> list({int page = 1}) async =>
    _map(await ApiClient.dio.get('/announcements', queryParameters: {'page': page}));

  /// Buatan sendiri (termasuk kedaluwarsa): {items, page, hasMore}.
  Future<Map<String, dynamic>> mine({int page = 1}) async =>
    _map(await ApiClient.dio.get('/announcements/mine', queryParameters: {'page': page}));

  Future<List<dynamic>> forClass(String classId) async =>
    List<dynamic>.from((await ApiClient.dio.get('/classes/$classId/announcements')).data['data'] as List);

  Future<Map<String, dynamic>> create(Map<String, dynamic> body) async => _map(await ApiClient.dio.post('/announcements', data: body));

  Future<Map<String, dynamic>> update(String id, Map<String, dynamic> body) async =>
    _map(await ApiClient.dio.put('/announcements/$id', data: body));

  Future<void> delete(String id) async {
    await ApiClient.dio.delete('/announcements/$id');
  }
}
