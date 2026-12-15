import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'support/no_home.dart';
import 'package:mobile_app/core/theme/app_theme.dart';
import 'package:mobile_app/features/lecturer/advisee_screen.dart';
import 'package:mobile_app/features/lecturer/final_grades_screen.dart';
import 'package:mobile_app/features/lecturer/grade_approvals_screen.dart';
import 'package:mobile_app/features/lecturer/grade_batch_review_screen.dart';
import 'package:mobile_app/features/lecturer/lecturer_home_screen.dart';
import 'package:mobile_app/providers/auth_provider.dart';
import 'package:mobile_app/services/grade_service.dart';
import 'package:mobile_app/services/lecturer_service.dart';
import 'package:mobile_app/services/student_service.dart';
import 'package:provider/provider.dart';

class FakeGradeService extends GradeService {
  Map<String, dynamic>? batch;
  bool isCoordinator = true;
  final saved = <String, double>{};
  int submits = 0;
  final revisions = <Map<String, dynamic>>[];
  final decisions = <String>[];
  String? returnedNote;

  @override
  Future<Map<String, dynamic>> getFinalGrades(String classId) async => {
    'batch': batch,
    'isCoordinator': isCoordinator,
    'students': [
      {'studentId': 'a', 'name': 'Ani', 'nim': '2505101001', 'removed': false, 'score': saved['a'] ?? 80.5, 'letter': 'B',
        'assignmentAverage': 85.0, 'attendancePercent': 93, 'revision': null},
      {'studentId': 'b', 'name': 'Budi', 'nim': '2505101002', 'removed': false, 'score': saved['b'], 'letter': null,
        'assignmentAverage': null, 'attendancePercent': null, 'revision': null},
    ],
  };

  @override
  Future<Map<String, dynamic>> saveFinalGrade(String classId, String studentId, double score) async {
    saved[studentId] = score;
    return {'studentId': studentId, 'score': score, 'letter': gradeLetter(score)};
  }

  @override
  Future<Map<String, dynamic>> submitFinalGrades(String classId) async {
    submits++;
    batch = {'id': 'bt', 'status': 'submitted'};
    return batch!;
  }

  @override
  Future<Map<String, dynamic>> requestRevision(String classId, String studentId, double score, String reason) async {
    revisions.add({'studentId': studentId, 'score': score, 'reason': reason});
    return {'status': 'pending'};
  }

  @override
  Future<Map<String, dynamic>> listApprovals() async => {
    'batches': [
      {'id': 'bt1', 'kind': 'class', 'class': {'courseCode': 'TRPL301', 'courseName': 'Algoritma', 'classGroupName': 'TRPL 3A'},
        'period': {'label': '2026/2027 Ganjil'}, 'submittedBy': 'Dosen A', 'studentCount': 30},
      {'id': 'bt2', 'kind': 'import', 'class': null, 'studyProgram': {'code': 'TRPL'}, 'period': null, 'submittedBy': 'Admin TRPL', 'studentCount': 12},
    ],
    'revisions': [
      {'id': 'r1', 'student': {'name': 'Budi', 'nim': '2505101002'}, 'course': {'code': 'TRPL301', 'name': 'Algoritma'},
        'oldScore': 50, 'oldLetter': 'D', 'newScore': 82, 'newLetter': 'A', 'reason': 'UAS terlewat', 'requestedBy': 'Dosen A'},
    ],
  };

  @override
  Future<Map<String, dynamic>> getBatch(String batchId) async => {
    'id': batchId, 'kind': 'class', 'status': 'submitted',
    'class': {'courseCode': 'TRPL301', 'courseName': 'Algoritma', 'classGroupName': 'TRPL 3A'},
    'grades': [{'studentId': 'a', 'name': 'Ani', 'nim': '2505101001', 'courseCode': 'TRPL301', 'score': 85, 'letter': 'A'}],
  };

  @override
  Future<void> approveBatch(String batchId) async => decisions.add('approve:$batchId');

  @override
  Future<void> returnBatch(String batchId, String note) async {
    decisions.add('return:$batchId');
    returnedNote = note;
  }

  @override
  Future<void> decideRevision(String revisionId, bool approve, {String? note}) async =>
    decisions.add('${approve ? 'approve' : 'reject'}:$revisionId');
}

class EmptyLecturerService extends LecturerService {
  @override
  Future<List<dynamic>> getHomeAssignments() async => [];
  @override
  Future<List<dynamic>> getClasses() async => [];
}

class ProfileWith extends StudentService {
  final List<dynamic> positions;
  ProfileWith(this.positions);
  @override
  Future<Map<String, dynamic>> getProfile() async => {'id': 'l1', 'role': 'lecturer', 'name': 'Dosen', 'nip': '1980', 'positions': positions};
}

Widget app(Widget home, {List<dynamic> positions = const []}) => ChangeNotifierProvider<AuthProvider>(
  create: (_) => AuthProvider()..user = {'id': 'l1', 'role': 'lecturer', 'name': 'Dosen', 'nip': '1980', 'positions': positions},
  child: MaterialApp(theme: AppTheme.light, home: home),
);

void setView(WidgetTester tester) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(800, 1600);
  addTearDown(tester.view.reset);
}

void main() {
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  test('huruf nilai mengikuti skala', () {
    expect([100, 81, 80.9, 71, 70.9, 61, 60.9, 41, 40.9, 0].map(gradeLetter).toList(),
      ['A', 'A', 'B', 'B', 'C', 'C', 'D', 'D', 'E', 'E']);
  });

  testWidgets('Nilai akhir: acuan tampil, ketik 82 → A, simpan per mahasiswa, lalu kunci & ajukan', (tester) async {
    setView(tester);
    final service = FakeGradeService();
    await tester.pumpWidget(app(FinalGradesScreen(classId: 'k1', service: service)));
    await tester.pumpAndSettle();
    expect(find.text('Tugas 85 · Hadir 93%'), findsOneWidget);
    expect(find.text('Tugas - · Hadir -'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('score-b')), '82');
    await tester.pump();
    expect(find.byKey(const Key('letter-b')), findsOneWidget);
    expect(tester.widget<Text>(find.byKey(const Key('letter-b'))).data, 'A');
    await tester.tap(find.text('Simpan nilai'));
    await tester.pumpAndSettle();
    expect(service.saved, {'b': 82});

    await tester.tap(find.text('Kunci & ajukan'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ajukan'));
    await tester.pumpAndSettle();
    expect(service.submits, 1);
    expect(find.text('Menunggu pengesahan Kaprodi'), findsOneWidget);
    expect(find.byKey(const Key('score-a')), findsNothing);
  });

  testWidgets('Bukan koordinator tidak melihat Kunci & ajukan; batch dikembalikan menampilkan catatan', (tester) async {
    setView(tester);
    final service = FakeGradeService()
      ..isCoordinator = false
      ..batch = {'id': 'bt', 'status': 'returned', 'reviewNote': 'Cek nilai Budi'};
    await tester.pumpWidget(app(FinalGradesScreen(classId: 'k1', service: service)));
    await tester.pumpAndSettle();
    expect(find.text('Kunci & ajukan'), findsNothing);
    expect(find.text('Cek nilai Budi'), findsOneWidget);
    expect(find.byKey(const Key('score-a')), findsOneWidget);
  });

  testWidgets('Nilai disahkan: Ajukan revisi mengirim nilai + alasan', (tester) async {
    setView(tester);
    final service = FakeGradeService()..batch = {'id': 'bt', 'status': 'approved'};
    await tester.pumpWidget(app(FinalGradesScreen(classId: 'k1', service: service)));
    await tester.pumpAndSettle();
    expect(find.text('Disahkan Kaprodi'), findsOneWidget);
    await tester.tap(find.byKey(const Key('revise-a')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('revisionScore')), '90');
    await tester.enterText(find.byKey(const Key('revisionReason')), 'Nilai UAS terlewat');
    await tester.tap(find.text('Kirim revisi'));
    await tester.pumpAndSettle();
    expect(service.revisions.single, {'studentId': 'a', 'score': 90.0, 'reason': 'Nilai UAS terlewat'});
    expect(tester.takeException(), isNull);
  });

  testWidgets('Pengesahan: antrean kelas, impor, dan revisi; setujui revisi', (tester) async {
    setView(tester);
    final service = FakeGradeService();
    String? opened;
    await tester.pumpWidget(app(GradeApprovalsScreen(service: service, openBatch: (id) async => opened = id)));
    await tester.pumpAndSettle();
    expect(find.text('TRPL301 · Algoritma'), findsOneWidget);
    expect(find.text('Impor nilai lama · TRPL'), findsOneWidget);
    expect(find.text('Budi · TRPL301'), findsOneWidget);
    expect(find.text('50 D → 82 A'), findsOneWidget);
    await tester.tap(find.text('TRPL301 · Algoritma'));
    await tester.pumpAndSettle();
    expect(opened, 'bt1');
    await tester.tap(find.text('Setujui'));
    await tester.pumpAndSettle();
    expect(service.decisions, ['approve:r1']);
  });

  testWidgets('Rincian batch: Kembalikan butuh catatan; Sahkan memanggil service', (tester) async {
    setView(tester);
    final service = FakeGradeService();
    await tester.pumpWidget(app(GradeBatchReviewScreen(batchId: 'bt1', service: service)));
    await tester.pumpAndSettle();
    expect(find.text('Ani'), findsOneWidget);
    await tester.tap(find.text('Kembalikan'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kembalikan ke dosen'));
    await tester.pump();
    expect(service.decisions, isEmpty);
    await tester.enterText(find.byKey(const Key('returnNote')), 'Cek nilai Ani');
    await tester.pump();
    await tester.tap(find.text('Kembalikan ke dosen'));
    await tester.pumpAndSettle();
    expect(service.decisions, ['return:bt1']);
    expect(service.returnedNote, 'Cek nilai Ani');

    await tester.pumpWidget(app(GradeBatchReviewScreen(key: const Key('b'), batchId: 'bt2', service: service)));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sahkan'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sahkan').last);
    await tester.pumpAndSettle();
    expect(service.decisions.last, 'approve:bt2');
  });

  testWidgets('Kartu Pengesahan Nilai hanya untuk Kaprodi', (tester) async {
    await tester.pumpWidget(app(LecturerHomeScreen(service: EmptyLecturerService(), profileService: ProfileWith(const []), homeService: NoHome())));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Pengesahan Nilai'), findsNothing);

    final kaprodi = [{'position': 'kaprodi', 'studyProgramCode': 'TRPL'}];
    await tester.pumpWidget(app(LecturerHomeScreen(key: const Key('k'), service: EmptyLecturerService(), profileService: ProfileWith(kaprodi), homeService: NoHome()), positions: kaprodi));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Pengesahan Nilai'), findsOneWidget);
  });

  testWidgets('Daftar perwalian menampilkan IPK dan SKS', (tester) async {
    await tester.pumpWidget(app(const AdviseeScreen(advisee: {
      'classGroup': {'name': 'TRPL 3A'},
      'students': [
        {'name': 'Ani', 'nim': '2505101001', 'semester': 3, 'gpa': 3.5, 'totalCredits': 40},
        {'name': 'Budi', 'nim': '2505101002', 'semester': 3, 'gpa': null, 'totalCredits': 0},
      ],
    })));
    expect(find.text('IPK 3.50 · 40 SKS'), findsOneWidget);
    expect(find.text('IPK - · 0 SKS'), findsOneWidget);
  });
}
