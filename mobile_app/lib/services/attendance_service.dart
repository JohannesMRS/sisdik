import 'package:dio/dio.dart';
import '../core/api_client.dart';

/// Hasil kamera mode capture: tantangan liveness + foto lurus dan foto menoleh.
class FaceCapture {
  final String challengeId;
  final List<int> selfie;
  final List<int> selfieTurn;
  const FaceCapture({required this.challengeId, required this.selfie, required this.selfieTurn});
}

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

  // ---- Mahasiswa ----

  Future<Map<String, dynamic>> getStudentAttendance(String classId) async =>
    _data(await ApiClient.dio.get('/student/classes/$classId/attendance'));

  /// Tanpa wajah dikirim sebagai JSON; dengan wajah sebagai multipart.
  Future<Map<String, dynamic>> checkIn(String sessionId, String code, {FaceCapture? face}) async {
    final Object body = face == null
      ? {'code': code}
      : FormData.fromMap({
          'code': code,
          'challengeId': face.challengeId,
          'selfie': MultipartFile.fromBytes(face.selfie, filename: 'selfie.jpg', contentType: DioMediaType('image', 'jpeg')),
          'selfieTurn': MultipartFile.fromBytes(face.selfieTurn, filename: 'selfie-turn.jpg', contentType: DioMediaType('image', 'jpeg')),
        });
    return _data(await ApiClient.dio.post('/student/attendance-sessions/$sessionId/check-in', data: body));
  }
}

/// Label tampilan status presensi.
const attendanceStatusLabels = {'hadir': 'Hadir', 'izin': 'Izin', 'sakit': 'Sakit', 'alpa': 'Alpa'};

/// `482913` → `482 913` agar mudah dibacakan di kelas.
String formatAttendanceCode(String code) => code.length == 6 ? '${code.substring(0, 3)} ${code.substring(3)}' : code;
