import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_app/core/widgets/stat_tile.dart';
import 'package:mobile_app/features/home/home_stats.dart';
import 'package:mobile_app/services/announcement_seen_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('studentStats melewati IPK/SKS yang kosong dan menghitung tugas aktif', () {
    final tiles = studentStats({'gpa': null}, [
      {'status': 'Belum dikumpulkan'},
      {'status': 'Sudah dikumpulkan'},
      {'status': 'Lewat deadline'},
    ]);
    expect(tiles.map((t) => t.label), ['Tugas aktif']);
    expect(tiles.single.value, '1');
    final full = studentStats({'gpa': 3.5, 'totalCredits': 84}, const []);
    expect(full.map((t) => '${t.label}=${t.value}'), ['IPK=3.50', 'SKS lulus=84', 'Tugas aktif=0']);
  });

  test('lecturerStats melewati data yang belum dimuat; adminStats empat ubin', () {
    expect(lecturerStats(null, null), isEmpty);
    expect(lecturerStats(3, 2).map((t) => t.value), ['3', '2']);
    expect(adminStats({'students': 124}).map((t) => t.value), ['124', '0', '0', '0']);
  });

  test('hasNewAnnouncement membandingkan createdAt terbaru dengan kunjungan terakhir', () {
    expect(hasNewAnnouncement(const [], null), isFalse);
    expect(hasNewAnnouncement([{'createdAt': null}], null), isFalse);
    final list = [{'createdAt': '2026-12-16T10:00:00Z'}, {'createdAt': '2026-12-15T10:00:00Z'}];
    expect(hasNewAnnouncement(list, null), isTrue);
    expect(hasNewAnnouncement(list, DateTime.utc(2026, 12, 16, 9)), isTrue);
    expect(hasNewAnnouncement(list, DateTime.utc(2026, 12, 16, 11)), isFalse);
  });

  testWidgets('StatSummaryLine: satu baris teks, tanpa ubin, aman di 360 dp teks 1.3×', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 800);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(home: MediaQuery(
      data: const MediaQueryData(textScaler: TextScaler.linear(1.3)),
      child: Scaffold(body: Padding(padding: const EdgeInsets.all(16), child: StatSummaryLine(items: studentStats({'gpa': 3.5, 'totalCredits': 84}, const [])))),
    )));
    expect(find.byType(StatTile), findsNothing);
    expect(find.text('3.50'), findsOneWidget);
    expect(find.text('IPK'), findsOneWidget);
    expect(find.text('SKS lulus'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('AnnouncementSeenStore menyimpan per pengguna', () async {
    SharedPreferences.setMockInitialValues({});
    final store = AnnouncementSeenStore();
    expect(await store.lastSeen('a'), isNull);
    await store.markSeen('a', DateTime.utc(2026, 12, 16, 9));
    expect(await store.lastSeen('a'), DateTime.utc(2026, 12, 16, 9));
    expect(await store.lastSeen('b'), isNull);
  });
}
