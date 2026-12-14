import '../core/api_client.dart';

/// Presensi (Fase 2B). Sisi dosen: buka/tutup sesi, ubah status, rekap.
class AttendanceService {
  Map<String, dynamic> _data(dynamic response) => Map<String, dynamic>.from(response.data['data'] as Map);

  Future<Map<String, dynamic>> listSessions(String classId) async =>
    _data(await ApiClient.dio.get('/lecturer/classes/$classId/attendance-sessions'));

  Future<Map<String, dynamic>> openSession(String classId, {int? meetingNumber, required int durationMinutes, required bool requireFace}) async =>
    _data(await ApiClient.dio.post('/lecturer/classes/$classId/attendance-sessions', data: {
      'meetingNumber': ?meetingNumber,
      'durationMinutes': durationMinutes,
      'requireFace': requireFace,
    }));

  Future<Map<String, dynamic>> getSession(String sessionId) async =>
    _data(await ApiClient.dio.get('/lecturer/attendance-sessions/$sessionId'));

  Future<void> closeSession(String sessionId) async {
    await ApiClient.dio.post('/lecturer/attendance-sessions/$sessionId/close');
  }

  Future<void> deleteSession(String sessionId) async {
    await ApiClient.dio.delete('/lecturer/attendance-sessions/$sessionId');
  }

  Future<void> setStatus(String sessionId, String studentId, String status) async {
    await ApiClient.dio.put('/lecturer/attendance-sessions/$sessionId/students/$studentId', data: {'status': status});
  }

  Future<Map<String, dynamic>> getRecap(String classId) async =>
    _data(await ApiClient.dio.get('/lecturer/classes/$classId/attendance-recap'));
}

/// Label tampilan status presensi.
const attendanceStatusLabels = {'hadir': 'Hadir', 'izin': 'Izin', 'sakit': 'Sakit', 'alpa': 'Alpa'};

/// `482913` → `482 913` agar mudah dibacakan di kelas.
String formatAttendanceCode(String code) => code.length == 6 ? '${code.substring(0, 3)} ${code.substring(3)}' : code;
