import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:mobile_app/core/theme/app_theme.dart';
import 'package:mobile_app/features/admin/period_list_screen.dart';
import 'package:mobile_app/features/admin/student_import_screen.dart';
import 'package:mobile_app/providers/auth_provider.dart';
import 'package:mobile_app/services/admin_service.dart';

class StructureFakeService extends AdminService {
  bool importValid = true;
  final calls = <bool>[];

  @override
  Future<List<dynamic>> getPeriods() async => [
    {'id': 'a', 'label': '2026/2027 Ganjil', 'isActive': true},
    {'id': 'b', 'label': '2025/2026 Genap', 'isActive': false},
  ];

  @override
  Future<Map<String, dynamic>> importStudents({required List<int> bytes, required String filename, String? studyProgramId, required bool dryRun}) async {
    calls.add(dryRun);
    if (!importValid) {
      final request = RequestOptions(path: '/admin/students/import');
      throw DioException(
        requestOptions: request,
        response: Response(requestOptions: request, statusCode: 400, data: {
          'error': {'code': 'IMPORT_INVALID', 'message': 'Data CSV tidak valid.', 'details': [
            {'line': 3, 'field': 'nim', 'message': 'NIM sudah terdaftar.'},
          ]},
        }),
        type: DioExceptionType.badResponse,
      );
    }
    return {'total': 2, 'created': 2, 'classGroupsCreated': ['TRPL 2086-A']};
  }
}

Widget app(Widget home) => ChangeNotifierProvider<AuthProvider>.value(
  value: AuthProvider()
    ..user = {'role': 'admin', 'adminScope': {'scope': 'study_program', 'studyProgram': {'id': 'p1', 'code': 'TRPL', 'name': 'TRPL'}}},
  child: MaterialApp(theme: AppTheme.light, home: home),
);

Future<PickedCsv?> pick() async => (name: 'mhs.csv', bytes: 'nim,nama,angkatan,rombel,email\n'.codeUnits);

void main() {
  testWidgets('daftar periode menandai periode aktif', (tester) async {
    await tester.pumpWidget(app(PeriodListScreen(service: StructureFakeService())));
    await tester.pumpAndSettle();
    expect(find.text('2026/2027 Ganjil'), findsOneWidget);
    expect(find.text('Aktif'), findsOneWidget);
  });

  testWidgets('import menampilkan error per baris dan Simpan nonaktif', (tester) async {
    final service = StructureFakeService()..importValid = false;
    await tester.pumpWidget(app(StudentImportScreen(service: service, pickCsv: pick)));
    await tester.tap(find.text('Pilih file CSV'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Baris 3'), findsOneWidget);
    expect(find.text('NIM sudah terdaftar.'), findsOneWidget);
    await tester.tap(find.byKey(const Key('importSaveButton')), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(service.calls, [true]);
  });

  testWidgets('pratinjau bersih mengaktifkan Simpan', (tester) async {
    final service = StructureFakeService();
    await tester.pumpWidget(app(StudentImportScreen(service: service, pickCsv: pick)));
    await tester.tap(find.text('Pilih file CSV'));
    await tester.pumpAndSettle();
    expect(find.text('Simpan 2 mahasiswa'), findsOneWidget);
    await tester.ensureVisible(find.byKey(const Key('importSaveButton')));
    await tester.tap(find.byKey(const Key('importSaveButton')));
    await tester.pumpAndSettle();
    expect(service.calls, [true, false]);
  });
}
