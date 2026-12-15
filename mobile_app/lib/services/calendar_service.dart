import '../core/api_client.dart';

/// Kalender akademik (Fase 4A): semua peran membaca; admin jurusan mengelola.
class CalendarService {
  Map<String, dynamic> _map(dynamic response) => Map<String, dynamic>.from(response.data['data'] as Map);

  /// Agenda satu periode (default periode aktif), urut tanggal mulai.
  Future<List<dynamic>> list({String? periodId}) async => List<dynamic>.from(
    (await ApiClient.dio.get('/academic-events', queryParameters: {'periodId': ?periodId})).data['data'] as List,
  );

  /// `body` = {periodId, title, kind, startsOn 'YYYY-MM-DD', endsOn, description}.
  Future<Map<String, dynamic>> create(Map<String, dynamic> body) async => _map(await ApiClient.dio.post('/admin/academic-events', data: body));

  Future<Map<String, dynamic>> update(String id, Map<String, dynamic> body) async =>
    _map(await ApiClient.dio.put('/admin/academic-events/$id', data: body));

  Future<void> delete(String id) async {
    await ApiClient.dio.delete('/admin/academic-events/$id');
  }
}
