import '../core/api_client.dart';

/// Jadwal per kelas (Fase 4A): admin mengelola slot; dosen melihat jadwal mingguan.
class ScheduleService {
  List<dynamic> _list(dynamic response) => List<dynamic>.from(response.data['data'] as List);

  Future<List<dynamic>> list(String classId) async => _list(await ApiClient.dio.get('/admin/classes/$classId/schedules'));

  /// `slot` = {dayOfWeek, startTime 'HH:MM', endTime, room}; mengembalikan semua slot kelas terbaru.
  Future<List<dynamic>> create(String classId, Map<String, dynamic> slot) async =>
    _list(await ApiClient.dio.post('/admin/classes/$classId/schedules', data: slot));

  Future<List<dynamic>> update(String classId, String id, Map<String, dynamic> slot) async =>
    _list(await ApiClient.dio.put('/admin/classes/$classId/schedules/$id', data: slot));

  Future<List<dynamic>> delete(String classId, String id) async =>
    _list(await ApiClient.dio.delete('/admin/classes/$classId/schedules/$id'));

  /// Senin–Sabtu: [{dayOfWeek, items[{courseCode, courseName, classLabel, startTime, endTime, room}]}].
  Future<List<dynamic>> weekly() async => _list(await ApiClient.dio.get('/lecturer/schedule'));
}
