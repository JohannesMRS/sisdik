import '../core/api_client.dart';

/// Huruf nilai sesuai skala resmi: A ≥ 81, B ≥ 71, C ≥ 61, D ≥ 41, E di bawahnya.
String gradeLetter(num score) => score >= 81
  ? 'A'
  : score >= 71
    ? 'B'
    : score >= 61
      ? 'C'
      : score >= 41
        ? 'D'
        : 'E';

/// Label status batch nilai.
const gradeBatchStatusLabels = {
  'draft': 'Draft',
  'submitted': 'Menunggu pengesahan Kaprodi',
  'approved': 'Disahkan Kaprodi',
  'returned': 'Dikembalikan Kaprodi',
};

/// Nilai akhir (Fase 3): dosen pengampu dan Kaprodi.
class GradeService {
  Map<String, dynamic> _data(dynamic response) => Map<String, dynamic>.from(response.data['data'] as Map);

  // ---- Dosen pengampu ----

  Future<Map<String, dynamic>> getFinalGrades(String classId) async =>
    _data(await ApiClient.dio.get('/lecturer/classes/$classId/final-grades'));

  Future<Map<String, dynamic>> saveFinalGrade(String classId, String studentId, double score) async =>
    _data(await ApiClient.dio.put('/lecturer/classes/$classId/final-grades/$studentId', data: {'score': score}));

  Future<Map<String, dynamic>> submitFinalGrades(String classId) async =>
    _data(await ApiClient.dio.post('/lecturer/classes/$classId/final-grades/submit'));

  Future<Map<String, dynamic>> requestRevision(String classId, String studentId, double score, String reason) async =>
    _data(await ApiClient.dio.post('/lecturer/classes/$classId/final-grades/$studentId/revisions',
      data: {'score': score, 'reason': reason}));

  // ---- Kaprodi ----

  Future<Map<String, dynamic>> listApprovals() async => _data(await ApiClient.dio.get('/lecturer/grade-approvals'));

  Future<Map<String, dynamic>> getBatch(String batchId) async =>
    _data(await ApiClient.dio.get('/lecturer/grade-approvals/batches/$batchId'));

  Future<void> approveBatch(String batchId) async {
    await ApiClient.dio.post('/lecturer/grade-approvals/batches/$batchId/approve');
  }

  Future<void> returnBatch(String batchId, String note) async {
    await ApiClient.dio.post('/lecturer/grade-approvals/batches/$batchId/return', data: {'note': note});
  }

  Future<void> decideRevision(String revisionId, bool approve, {String? note}) async {
    await ApiClient.dio.post('/lecturer/grade-approvals/revisions/$revisionId/${approve ? 'approve' : 'reject'}',
      data: {'note': ?note});
  }
}
