import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_app/core/widgets/stat_tile.dart';
import 'package:mobile_app/features/home/home_stats.dart';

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

  testWidgets('StatTileGrid 3 per baris di layar 360 dengan teks 1.3× tanpa overflow', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 800);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(home: MediaQuery(
      data: const MediaQueryData(textScaler: TextScaler.linear(1.3)),
      child: Scaffold(body: Padding(padding: const EdgeInsets.all(16), child: StatTileGrid(items: studentStats({'gpa': 3.5, 'totalCredits': 84}, const [])))),
    )));
    expect(find.byType(StatTile), findsNWidgets(3));
    expect(tester.takeException(), isNull);
  });
}
