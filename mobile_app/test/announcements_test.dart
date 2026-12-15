import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_app/core/theme/app_theme.dart';
import 'package:mobile_app/features/announcements/announcement_detail_screen.dart';
import 'package:mobile_app/features/announcements/announcement_form_screen.dart';
import 'package:mobile_app/features/announcements/announcement_list_screen.dart';
import 'package:mobile_app/features/announcements/announcement_viewer.dart';
import 'package:mobile_app/services/admin_service.dart';
import 'package:mobile_app/services/announcement_service.dart';

Map<String, dynamic> item(String id, String title, {bool pinned = false, String label = 'Seluruh jurusan', String author = 'Admin Jurusan', String authorId = 'u-admin'}) => {
  'id': id, 'title': title, 'body': 'Isi $title', 'scope': 'department', 'audience': 'all', 'targetLabel': label,
  'authorId': authorId, 'authorName': author, 'pinned': pinned, 'createdAt': '2026-12-10T03:00:00Z', 'expiresAt': null,
};

class FakeAnnouncementService extends AnnouncementService {
  final pages = <int, Map<String, dynamic>>{
    1: {'items': [item('1', 'Libur semester', pinned: true), item('2', 'Info TRPL', label: 'TRPL · Angkatan 2025', author: 'Admin TRPL')], 'page': 1, 'hasMore': true},
    2: {'items': [item('3', 'Info lama')], 'page': 2, 'hasMore': false},
  };
  final created = <Map<String, dynamic>>[];
  final deleted = <String>[];

  @override
  Future<Map<String, dynamic>> list({int page = 1}) async => pages[page]!;

  @override
  Future<Map<String, dynamic>> mine({int page = 1}) async => {'items': [item('9', 'Milik saya')], 'page': 1, 'hasMore': false};

  @override
  Future<Map<String, dynamic>> create(Map<String, dynamic> body) async {
    created.add(body);
    return item('new', body['title'].toString());
  }

  @override
  Future<void> delete(String id) async => deleted.add(id);
}

class FakeAdminService extends AdminService {
  @override
  Future<List<dynamic>> getClassGroups({String? studyProgramId, int? cohortYear}) async => [
    {'id': 'g1', 'name': 'TRPL 3A'},
    {'id': 'g2', 'name': 'TRPL 3B'},
  ];
}

const deptAdmin = AnnouncementViewer(role: 'admin', userId: 'u-admin', isDepartmentAdmin: true);
const prodiAdmin = AnnouncementViewer(role: 'admin', userId: 'u-trpl', isDepartmentAdmin: false);
const student = AnnouncementViewer(role: 'student', userId: 'u-s1', isDepartmentAdmin: false);

Widget app(Widget home) => MaterialApp(theme: AppTheme.light, home: home);

void setView(WidgetTester tester) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(800, 1600);
  addTearDown(tester.view.reset);
}

void main() {
  testWidgets('Daftar: disematkan bertanda pin, label sasaran, "Muat lagi" menambah halaman berikutnya', (tester) async {
    setView(tester);
    await tester.pumpWidget(app(AnnouncementListScreen(service: FakeAnnouncementService(), viewer: student)));
    await tester.pumpAndSettle();
    expect(find.text('Libur semester'), findsOneWidget);
    expect(find.byIcon(Icons.push_pin_rounded), findsOneWidget);
    expect(find.textContaining('TRPL · Angkatan 2025'), findsOneWidget);
    expect(find.byType(FloatingActionButton), findsNothing);
    await tester.tap(find.text('Muat lagi'));
    await tester.pumpAndSettle();
    expect(find.text('Info lama'), findsOneWidget);
    expect(find.text('Muat lagi'), findsNothing);
  });

  testWidgets('Daftar admin: tombol buat dan filter "Buatan saya"', (tester) async {
    setView(tester);
    await tester.pumpWidget(app(AnnouncementListScreen(service: FakeAnnouncementService(), viewer: deptAdmin)));
    await tester.pumpAndSettle();
    expect(find.byType(FloatingActionButton), findsOneWidget);
    await tester.tap(find.text('Buatan saya'));
    await tester.pumpAndSettle();
    expect(find.text('Milik saya'), findsOneWidget);
    expect(find.text('Libur semester'), findsNothing);
  });

  testWidgets('Detail: isi teks polos, hanya https:// menjadi tautan', (tester) async {
    setView(tester);
    final announcement = {
      ...item('1', 'Tautan'),
      'body': '<b>tebal</b> buka https://meet.google.com/abc atau javascript:alert(1)',
    };
    await tester.pumpWidget(app(AnnouncementDetailScreen(announcement: announcement, service: FakeAnnouncementService(), viewer: student)));
    await tester.pumpAndSettle();
    final rich = tester.widget<RichText>(find.descendant(of: find.byKey(const Key('announcementBody')), matching: find.byType(RichText)));
    final spans = <TextSpan>[];
    rich.text.visitChildren((span) { if (span is TextSpan) spans.add(span); return true; });
    final plain = spans.map((s) => s.text ?? '').join();
    expect(plain, '<b>tebal</b> buka https://meet.google.com/abc atau javascript:alert(1)');
    final linked = spans.where((s) => s.recognizer is TapGestureRecognizer).map((s) => s.text).toList();
    expect(linked, ['https://meet.google.com/abc']);
    expect(find.text('Hapus'), findsNothing);
  });

  testWidgets('Detail: pembuat bisa menghapus setelah konfirmasi', (tester) async {
    setView(tester);
    final service = FakeAnnouncementService();
    await tester.pumpWidget(app(AnnouncementDetailScreen(announcement: item('1', 'Milik admin'), service: service, viewer: deptAdmin)));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hapus'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Hapus'));
    await tester.pumpAndSettle();
    expect(service.deleted, ['1']);
  });

  testWidgets('Form admin prodi: sasaran Rombel wajib memilih rombel; judul kosong ditolak', (tester) async {
    setView(tester);
    final service = FakeAnnouncementService();
    await tester.pumpWidget(app(AnnouncementFormScreen(service: service, adminService: FakeAdminService(), viewer: prodiAdmin)));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Rombel'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('announcementSave')));
    await tester.pumpAndSettle();
    expect(find.text('Judul wajib diisi.'), findsOneWidget);
    expect(find.text('Rombel wajib dipilih.'), findsOneWidget);
    expect(service.created, isEmpty);

    await tester.enterText(find.byKey(const Key('announcementTitle')), 'Kuliah pengganti');
    await tester.enterText(find.byKey(const Key('announcementBody')), 'Kamis 13:00 di A101.');
    await tester.tap(find.byKey(const Key('announcementGroup')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('TRPL 3B').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('announcementSave')));
    await tester.pumpAndSettle();
    expect(service.created.single, {
      'scope': 'study_program', 'audience': 'all', 'classGroupId': 'g2', 'title': 'Kuliah pengganti', 'body': 'Kamis 13:00 di A101.',
      'pinned': false, 'expiresAt': null,
    });
  });

  testWidgets('Form dosen dari detail kelas: sasaran kelas tetap', (tester) async {
    setView(tester);
    final service = FakeAnnouncementService();
    await tester.pumpWidget(app(AnnouncementFormScreen(
      service: service,
      viewer: const AnnouncementViewer(role: 'lecturer', userId: 'u-l1', isDepartmentAdmin: false),
      presetClassId: 'c1',
      presetClassLabel: 'TRPL301 TRPL 3A',
    )));
    await tester.pumpAndSettle();
    expect(find.text('Untuk kelas TRPL301 TRPL 3A'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('announcementTitle')), 'Kuis');
    await tester.enterText(find.byKey(const Key('announcementBody')), 'Kuis minggu depan.');
    await tester.tap(find.byKey(const Key('announcementSave')));
    await tester.pumpAndSettle();
    expect(service.created.single, {
      'scope': 'class', 'classId': 'c1', 'title': 'Kuis', 'body': 'Kuis minggu depan.', 'pinned': false, 'expiresAt': null,
    });
  });
}
