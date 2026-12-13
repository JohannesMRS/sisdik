import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../core/api_client.dart';
import '../core/formatters.dart';

class StudentService {
  Future<List<dynamic>> getHomeAssignments() async {
    final response = await ApiClient.dio.get('/student/home/assignments');
    return List<dynamic>.from(response.data['data'] as List);
  }

  /// Kelas yang diikuti: periode aktif dulu, lalu riwayat.
  Future<List<dynamic>> getClasses() async {
    final response = await ApiClient.dio.get('/student/classes');
    return List<dynamic>.from(response.data['data'] as List);
  }

  Future<Map<String, dynamic>> getClassDetail(String classId) async {
    final response = await ApiClient.dio.get('/student/classes/$classId');
    return Map<String, dynamic>.from(response.data['data']);
  }

  Future<Map<String, dynamic>> downloadAttachment(String assignmentId) async {
    final response = await ApiClient.dio.get(
      '/student/assignments/$assignmentId/attachment',
      options: Options(responseType: ResponseType.bytes),
    );
    return {
      'bytes': response.data as List<int>,
      'filename': filenameFromContentDisposition(response.headers.value('content-disposition')),
    };
  }

  Future<Map<String, dynamic>> getAssignmentDetail(String assignmentId) async {
    final response = await ApiClient.dio.get('/student/assignments/$assignmentId');
    return Map<String, dynamic>.from(response.data['data']);
  }

  Future<List<dynamic>> getSubmissionHistory(String assignmentId) async {
    final response = await ApiClient.dio.get('/student/assignments/$assignmentId/submissions');
    return List<dynamic>.from(response.data['data'] as List);
  }

  Future<void> uploadSubmission(String assignmentId, PlatformFile file, {required void Function(int, int) onProgress}) async {
    final bytes = await file.readAsBytes();

    final formData = FormData.fromMap({
      'file': MultipartFile.fromBytes(bytes, filename: file.name),
    });
    await ApiClient.dio.post(
      '/student/assignments/$assignmentId/submissions',
      data: formData,
      onSendProgress: onProgress,
    );
  }

  Future<Map<String, dynamic>> getProfile() async {
    const storage = FlutterSecureStorage();
    final deviceId = await storage.read(key: 'bio_device_id');
    final response = await ApiClient.dio.get(
      '/me',
      queryParameters: deviceId == null ? null : {'deviceId': deviceId},
    );
    return Map<String, dynamic>.from(response.data['data']);
  }

  Future<List<dynamic>> getPasswordHistories() async {
    final response = await ApiClient.dio.get('/me/password-histories');
    return List<dynamic>.from(response.data['data'] as List);
  }
}
