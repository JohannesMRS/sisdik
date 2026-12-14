import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import '../core/api_client.dart';
import '../core/formatters.dart';

class LecturerService {
  Future<List<dynamic>> getHomeAssignments() async {
    final response = await ApiClient.dio.get('/lecturer/home/assignments');
    return List<dynamic>.from(response.data['data'] as List);
  }

  Future<List<dynamic>> getClasses() async {
    final response = await ApiClient.dio.get('/lecturer/classes');
    return List<dynamic>.from(response.data['data'] as List);
  }

  Future<Map<String, dynamic>> getClass(String classId) async {
    final response = await ApiClient.dio.get('/lecturer/classes/$classId');
    return Map<String, dynamic>.from(response.data['data']);
  }

  Future<List<dynamic>> getAdvisees() async {
    final response = await ApiClient.dio.get('/lecturer/advisees');
    return List<dynamic>.from(response.data['data'] as List);
  }

  Future<Map<String, dynamic>> createAssignment(String classId, String title, String description, DateTime deadline) async {
    final response = await ApiClient.dio.post('/lecturer/classes/$classId/assignments', data: {
      'title': title,
      'description': description,
      'deadline': deadline.toUtc().toIso8601String(),
    });
    return Map<String, dynamic>.from(response.data['data']);
  }

  Future<Map<String, dynamic>> updateAssignment(String assignmentId, String title, String description, DateTime deadline) async {
    final response = await ApiClient.dio.put('/lecturer/assignments/$assignmentId', data: {
      'title': title,
      'description': description,
      'deadline': deadline.toUtc().toIso8601String(),
    });
    return Map<String, dynamic>.from(response.data['data']);
  }

  Future<void> deleteAssignment(String assignmentId) async {
    await ApiClient.dio.delete('/lecturer/assignments/$assignmentId');
  }

  Future<Map<String, dynamic>> getSubmissions(String assignmentId) async {
    final response = await ApiClient.dio.get('/lecturer/assignments/$assignmentId/submissions');
    return Map<String, dynamic>.from(response.data['data']);
  }

  Future<Map<String, dynamic>> downloadSubmission(String submissionId) async {
    final response = await ApiClient.dio.get(
      '/lecturer/submissions/$submissionId/file',
      options: Options(responseType: ResponseType.bytes),
    );
    return {
      'bytes': response.data as List<int>,
      // filename* (UTF-8) diutamakan; nama dibersihkan dari path sebelum disimpan di perangkat.
      'filename': filenameFromContentDisposition(response.headers.value('content-disposition')),
    };
  }

  /// Satu tugas hanya punya satu lampiran; unggah ulang menggantikan yang lama.
  Future<void> uploadAttachment(String assignmentId, PlatformFile file) async {
    final bytes = await file.readAsBytes();
    await ApiClient.dio.put('/lecturer/assignments/$assignmentId/attachment', data: FormData.fromMap({
      'file': MultipartFile.fromBytes(bytes, filename: file.name),
    }));
  }

  Future<void> removeAttachment(String assignmentId) async {
    await ApiClient.dio.delete('/lecturer/assignments/$assignmentId/attachment');
  }

  Future<Map<String, dynamic>> downloadAttachment(String assignmentId) async {
    final response = await ApiClient.dio.get(
      '/lecturer/assignments/$assignmentId/attachment',
      options: Options(responseType: ResponseType.bytes),
    );
    return {
      'bytes': response.data as List<int>,
      'filename': filenameFromContentDisposition(response.headers.value('content-disposition')),
    };
  }

  /// Link pertemuan daring kelas; `null` menghapus.
  Future<String?> setMeetingUrl(String classId, String? meetingUrl) async {
    final response = await ApiClient.dio.put('/lecturer/classes/$classId/meeting-url', data: {'meetingUrl': meetingUrl});
    return response.data['data']['meetingUrl'] as String?;
  }

  /// Jawaban lengkap, file, dan nilai satu mahasiswa untuk satu tugas.
  Future<Map<String, dynamic>> getStudentSubmission(String assignmentId, String studentId) async {
    final response = await ApiClient.dio.get('/lecturer/assignments/$assignmentId/students/$studentId');
    return Map<String, dynamic>.from(response.data['data']);
  }

  Future<Map<String, dynamic>> saveGrade(String assignmentId, String studentId, double score, String? comment) async {
    final response = await ApiClient.dio.put('/lecturer/assignments/$assignmentId/students/$studentId/grade', data: {
      'score': score,
      'comment': comment,
    });
    return Map<String, dynamic>.from(response.data['data']);
  }
}
