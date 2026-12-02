import '../core/api_client.dart';

/// Semua panggilan API admin (`/admin/*`). Data mentah dikembalikan apa adanya dari `data`.
class AdminService {
  Future<Map<String, dynamic>> _map(Future<dynamic> request) async =>
      Map<String, dynamic>.from((await request).data['data'] as Map);

  Future<List<dynamic>> _list(Future<dynamic> request) async =>
      List<dynamic>.from((await request).data['data'] as List);

  Map<String, dynamic>? _query(Map<String, Object?> values) {
    final query = <String, dynamic>{
      for (final entry in values.entries)
        if (entry.value != null && entry.value.toString().isNotEmpty) entry.key: entry.value,
    };
    return query.isEmpty ? null : query;
  }

  Future<Map<String, dynamic>> getSummary() => _map(ApiClient.dio.get('/admin/summary'));
  Future<List<dynamic>> getResetRequests() => _list(ApiClient.dio.get('/admin/password-reset-requests'));

  Future<List<dynamic>> getStudyPrograms() => _list(ApiClient.dio.get('/admin/study-programs'));
  Future<Map<String, dynamic>> createStudyProgram(String code, String name) =>
      _map(ApiClient.dio.post('/admin/study-programs', data: {'code': code, 'name': name}));
  Future<Map<String, dynamic>> updateStudyProgram(String id, String code, String name) =>
      _map(ApiClient.dio.put('/admin/study-programs/$id', data: {'code': code, 'name': name}));
  Future<void> deleteStudyProgram(String id) => ApiClient.dio.delete('/admin/study-programs/$id');

  Future<List<dynamic>> getCourses({int? semester, String? studyProgramId}) => _list(ApiClient.dio.get(
    '/admin/courses',
    queryParameters: _query({'semester': semester, 'studyProgramId': studyProgramId}),
  ));
  Future<Map<String, dynamic>> getCourse(String id) => _map(ApiClient.dio.get('/admin/courses/$id'));
  Future<Map<String, dynamic>> createCourse(Map<String, dynamic> body) => _map(ApiClient.dio.post('/admin/courses', data: body));
  Future<Map<String, dynamic>> updateCourse(String id, Map<String, dynamic> body) =>
      _map(ApiClient.dio.put('/admin/courses/$id', data: body));
  Future<void> deleteCourse(String id) => ApiClient.dio.delete('/admin/courses/$id');
  Future<void> assignLecturer(String courseId, String lecturerId) =>
      ApiClient.dio.post('/admin/courses/$courseId/lecturers', data: {'lecturerId': lecturerId});
  Future<void> unassignLecturer(String courseId, String lecturerId) =>
      ApiClient.dio.delete('/admin/courses/$courseId/lecturers/$lecturerId');

  Future<List<dynamic>> getStudents({String? q}) =>
      _list(ApiClient.dio.get('/admin/students', queryParameters: _query({'q': q})));
  Future<Map<String, dynamic>> getStudent(String id) => _map(ApiClient.dio.get('/admin/students/$id'));
  Future<Map<String, dynamic>> createStudent(Map<String, dynamic> body) => _map(ApiClient.dio.post('/admin/students', data: body));
  Future<Map<String, dynamic>> updateStudent(String id, Map<String, dynamic> body) =>
      _map(ApiClient.dio.put('/admin/students/$id', data: body));

  Future<List<dynamic>> getLecturers({String? q}) =>
      _list(ApiClient.dio.get('/admin/lecturers', queryParameters: _query({'q': q})));
  Future<Map<String, dynamic>> getLecturer(String id) => _map(ApiClient.dio.get('/admin/lecturers/$id'));
  Future<Map<String, dynamic>> createLecturer(Map<String, dynamic> body) => _map(ApiClient.dio.post('/admin/lecturers', data: body));
  Future<Map<String, dynamic>> updateLecturer(String id, Map<String, dynamic> body) =>
      _map(ApiClient.dio.put('/admin/lecturers/$id', data: body));

  Future<void> setActive(String userId, bool active) =>
      ApiClient.dio.post('/admin/users/$userId/${active ? 'activate' : 'deactivate'}');
  Future<void> resetPassword(String userId) => ApiClient.dio.post('/admin/users/$userId/reset-password');

  Future<Map<String, dynamic>> getCourseOptions(String studentId, int semester) =>
      _map(ApiClient.dio.get('/admin/students/$studentId/semesters/$semester/course-options'));
  Future<Map<String, dynamic>> setSemesterCourses(String studentId, int semester, String academicTerm, List<String> courseIds) =>
      _map(ApiClient.dio.put(
        '/admin/students/$studentId/semesters/$semester/courses',
        data: {'academicTerm': academicTerm, 'courseIds': courseIds},
      ));
}
