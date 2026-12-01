import 'package:dio/dio.dart';
import '../core/api_client.dart';
import '../core/formatters.dart';

class LecturerService {
  Future<List<dynamic>> getHomeAssignments() async {
    final response = await ApiClient.dio.get('/lecturer/home/assignments');
    return List<dynamic>.from(response.data['data'] as List);
  }

  Future<List<dynamic>> getCourses() async {
    final response = await ApiClient.dio.get('/lecturer/courses');
    return List<dynamic>.from(response.data['data'] as List);
  }

  Future<Map<String, dynamic>> getCourseAssignments(String courseId) async {
    final response = await ApiClient.dio.get('/lecturer/courses/$courseId/assignments');
    return Map<String, dynamic>.from(response.data['data']);
  }

  Future<Map<String, dynamic>> createAssignment(String courseId, String title, String description, DateTime deadline) async {
    final response = await ApiClient.dio.post('/lecturer/courses/$courseId/assignments', data: {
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
}
