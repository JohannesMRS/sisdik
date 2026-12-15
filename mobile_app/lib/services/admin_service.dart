import 'package:dio/dio.dart';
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
  /// Fase 4B: {items: [{type, label, user|null, ipAddress, count, firstAt, lastAt}]}; `days` 1–30.
  Future<Map<String, dynamic>> securityAlerts({int days = 7}) =>
      _map(ApiClient.dio.get('/admin/security-alerts', queryParameters: {'days': days}));
  Future<List<dynamic>> getResetRequests() => _list(ApiClient.dio.get('/admin/password-reset-requests'));

  Future<List<dynamic>> getStudyPrograms() => _list(ApiClient.dio.get('/admin/study-programs'));
  Future<Map<String, dynamic>> createStudyProgram(String code, String name, {String degreeLevel = 'D4'}) =>
      _map(ApiClient.dio.post('/admin/study-programs', data: {'code': code, 'name': name, 'degreeLevel': degreeLevel}));
  Future<Map<String, dynamic>> updateStudyProgram(String id, String code, String name, {String degreeLevel = 'D4'}) =>
      _map(ApiClient.dio.put('/admin/study-programs/$id', data: {'code': code, 'name': name, 'degreeLevel': degreeLevel}));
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

  Future<List<dynamic>> getStudents({String? q, String? studyProgramId}) =>
      _list(ApiClient.dio.get('/admin/students', queryParameters: _query({'q': q, 'studyProgramId': studyProgramId})));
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

  // Periode akademik (ubah/aktifkan/hapus: khusus admin jurusan).
  Future<List<dynamic>> getPeriods() => _list(ApiClient.dio.get('/admin/academic-periods'));
  Future<Map<String, dynamic>> createPeriod(Map<String, dynamic> body) => _map(ApiClient.dio.post('/admin/academic-periods', data: body));
  Future<Map<String, dynamic>> updatePeriod(String id, Map<String, dynamic> body) =>
      _map(ApiClient.dio.put('/admin/academic-periods/$id', data: body));
  Future<Map<String, dynamic>> activatePeriod(String id) => _map(ApiClient.dio.post('/admin/academic-periods/$id/activate'));
  Future<void> deletePeriod(String id) => ApiClient.dio.delete('/admin/academic-periods/$id');

  // Rombel.
  Future<List<dynamic>> getClassGroups({String? studyProgramId, int? cohortYear}) => _list(ApiClient.dio.get(
    '/admin/class-groups',
    queryParameters: _query({'studyProgramId': studyProgramId, 'cohortYear': cohortYear}),
  ));
  Future<Map<String, dynamic>> getClassGroup(String id) => _map(ApiClient.dio.get('/admin/class-groups/$id'));
  Future<Map<String, dynamic>> createClassGroup(Map<String, dynamic> body) => _map(ApiClient.dio.post('/admin/class-groups', data: body));
  Future<Map<String, dynamic>> updateClassGroup(String id, Map<String, dynamic> body) =>
      _map(ApiClient.dio.put('/admin/class-groups/$id', data: body));
  Future<void> deleteClassGroup(String id) => ApiClient.dio.delete('/admin/class-groups/$id');
  Future<Map<String, dynamic>> setClassGroupStatus(String id, String status) =>
      _map(ApiClient.dio.post('/admin/class-groups/$id/status', data: {'status': status}));

  // Akun admin prodi (khusus admin jurusan).
  // Kelas rombel (Fase 1B).
  Future<Map<String, dynamic>> getGroupClasses(String groupId) => _map(ApiClient.dio.get('/admin/class-groups/$groupId/classes'));
  Future<Map<String, dynamic>> openClasses(String groupId, List<Map<String, dynamic>> courses) =>
      _map(ApiClient.dio.post('/admin/class-groups/$groupId/classes', data: {'courses': courses}));
  Future<Map<String, dynamic>> getClass(String id) => _map(ApiClient.dio.get('/admin/classes/$id'));
  Future<Map<String, dynamic>> setClassLecturers(String id, List<String> lecturerIds, String coordinatorId) =>
      _map(ApiClient.dio.put('/admin/classes/$id/lecturers', data: {'lecturerIds': lecturerIds, 'coordinatorId': coordinatorId}));
  Future<Map<String, dynamic>> addClassMember(String id, String studentId) =>
      _map(ApiClient.dio.post('/admin/classes/$id/members', data: {'studentId': studentId}));
  Future<Map<String, dynamic>> removeClassMember(String id, String studentId) =>
      _map(ApiClient.dio.delete('/admin/classes/$id/members/$studentId'));
  Future<void> deleteClass(String id) => ApiClient.dio.delete('/admin/classes/$id');

  Future<List<dynamic>> getAdmins() => _list(ApiClient.dio.get('/admin/admins'));
  Future<Map<String, dynamic>> createAdmin(Map<String, dynamic> body) => _map(ApiClient.dio.post('/admin/admins', data: body));
  Future<Map<String, dynamic>> updateAdmin(String id, Map<String, dynamic> body) => _map(ApiClient.dio.put('/admin/admins/$id', data: body));
  Future<void> setAdminActive(String id, bool active) =>
      ApiClient.dio.post('/admin/admins/$id/${active ? 'activate' : 'deactivate'}');
  Future<void> resetAdminPassword(String id) => ApiClient.dio.post('/admin/admins/$id/reset-password');

  // Jabatan dosen.
  Future<List<dynamic>> getPositions({bool activeOnly = true}) =>
      _list(ApiClient.dio.get('/admin/positions', queryParameters: {'active': '$activeOnly'}));
  Future<Map<String, dynamic>> assignPosition(Map<String, dynamic> body) => _map(ApiClient.dio.post('/admin/positions', data: body));
  Future<Map<String, dynamic>> endPosition(String id) => _map(ApiClient.dio.post('/admin/positions/$id/end', data: {}));

  /// Import mahasiswa CSV. `dryRun` = pratinjau tanpa menyimpan.
  Future<Map<String, dynamic>> importStudents({
    required List<int> bytes,
    required String filename,
    String? studyProgramId,
    required bool dryRun,
  }) => _map(ApiClient.dio.post('/admin/students/import', data: FormData.fromMap({
    'file': MultipartFile.fromBytes(bytes, filename: filename),
    'dryRun': '$dryRun',
    'studyProgramId': ?studyProgramId,
  })));

  /// Import riwayat nilai lama (CSV). `dryRun` = pratinjau tanpa menyimpan.
  Future<Map<String, dynamic>> importGrades({required List<int> bytes, required String filename, required bool dryRun}) =>
    _map(ApiClient.dio.post('/admin/grade-imports', data: FormData.fromMap({
      'file': MultipartFile.fromBytes(bytes, filename: filename),
      'dryRun': '$dryRun',
    })));

  Future<List<dynamic>> listGradeImports() => _list(ApiClient.dio.get('/admin/grade-imports'));

  Future<void> deleteGradeImport(String id) async {
    await ApiClient.dio.delete('/admin/grade-imports/$id');
  }
}
