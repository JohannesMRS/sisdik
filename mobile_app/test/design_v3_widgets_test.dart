import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_app/core/theme/app_theme.dart';
import 'package:mobile_app/core/widgets/empty_state.dart';
import 'package:mobile_app/core/widgets/fade_slide_in.dart';
import 'package:mobile_app/core/widgets/home_header.dart';
import 'package:mobile_app/core/widgets/list_group.dart';
import 'package:mobile_app/core/widgets/primary_button.dart';
import 'package:mobile_app/core/widgets/skeleton_box.dart';
import 'package:mobile_app/core/widgets/stat_tile.dart';
import 'package:mobile_app/core/widgets/tonal_icon.dart';
import 'package:shimmer/shimmer.dart';
import 'package:provider/provider.dart';
import 'package:mobile_app/providers/auth_provider.dart';
import 'package:mobile_app/features/profile/profile_widgets.dart';
import 'package:mobile_app/core/widgets/profile_avatar.dart';

Widget wrap(Widget child, {bool reduceMotion = false, double textScale = 1}) => MaterialApp(
  theme: AppTheme.light,
  home: MediaQuery(
    data: MediaQueryData(disableAnimations: reduceMotion, textScaler: TextScaler.linear(textScale)),
    child: Scaffold(body: SingleChildScrollView(child: child)),
  ),
);

Color? boxColor(WidgetTester tester, Finder of) {
  final box = tester.widget<DecoratedBox>(find.descendant(of: of, matching: find.byType(DecoratedBox)).first);
  return (box.decoration as BoxDecoration).color;
}

void main() {
  testWidgets('TonalIcon: latar tonal dan ikon sesuai tone', (tester) async {
    await tester.pumpWidget(wrap(const TonalIcon(icon: Icons.warning_amber_rounded, tone: Tone.gold)));
    expect(boxColor(tester, find.byType(TonalIcon)), AppColors.goldSoft);
    expect(tester.widget<Icon>(find.byIcon(Icons.warning_amber_rounded)).color, AppColors.gold);
    expect(tester.getSize(find.byType(TonalIcon)), const Size(40, 40));
  });

  testWidgets('ListRow membungkus ikon leading dengan TonalIcon; ListGroup kartu berbayang', (tester) async {
    await tester.pumpWidget(wrap(ListGroup(children: [
      ListRow(leading: const Icon(Icons.lock_rounded), title: const Text('Ganti Password'), onTap: () {}),
      const ListRow(leading: Icon(Icons.history_rounded), leadingTone: Tone.gold, title: Text('Aktivitas')),
    ])));
    expect(find.byType(TonalIcon), findsNWidgets(2));
    expect(tester.widget<TonalIcon>(find.byType(TonalIcon).last).tone, Tone.gold);
    expect(find.byType(Divider), findsOneWidget);
    expect(tester.getSize(find.byType(ListRow).first).height, greaterThanOrEqualTo(56));
    final group = tester.widget<DecoratedBox>(find.descendant(of: find.byType(ListGroup), matching: find.byType(DecoratedBox)).first);
    final decoration = group.decoration as BoxDecoration;
    expect(decoration.boxShadow, AppShadows.card);
    expect(decoration.border, isNull);
  });

  testWidgets('StatTile: angka mono, semantik gabungan, dan ketuk', (tester) async {
    final handle = tester.ensureSemantics();
    var taps = 0;
    await tester.pumpWidget(wrap(StatTile(icon: Icons.school_rounded, label: 'IPK', value: '3.62', onTap: () => taps++)));
    expect(tester.widget<Text>(find.text('3.62')).style?.fontFamily, AppFonts.mono);
    expect(find.bySemanticsLabel(RegExp('IPK 3.62')), findsOneWidget);
    await tester.tap(find.byType(StatTile));
    expect(taps, 1);
    handle.dispose();
  });

  testWidgets('Tiga StatTile di lebar 360 dengan teks 1.3× tidak overflow', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 800);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(wrap(
      const Padding(
        padding: EdgeInsets.all(16),
        child: Row(children: [
          Expanded(child: StatTile(icon: Icons.school_rounded, label: 'IPK', value: '3.62')),
          SizedBox(width: 8),
          Expanded(child: StatTile(icon: Icons.done_all_rounded, label: 'SKS lulus', value: '142')),
          SizedBox(width: 8),
          Expanded(child: StatTile(icon: Icons.assignment_rounded, label: 'Tugas aktif', value: '12', tone: Tone.gold)),
        ]),
      ),
      textScale: 1.3,
    ));
    expect(tester.takeException(), isNull);
  });

  testWidgets('HomeHeader: satu baris sapaan, lonceng bertitik, tanpa latar navy', (tester) async {
    var tapped = false;
    await tester.pumpWidget(wrap(HomeHeader(greeting: 'Selamat malam, Budi!', hasNew: true, onBell: () => tapped = true)));
    expect(find.text('Selamat malam, Budi!'), findsOneWidget);
    expect(find.byTooltip('Pengumuman, ada yang baru'), findsOneWidget);
    final navy = find.byWidgetPredicate((w) => w is DecoratedBox && w.decoration is BoxDecoration && (w.decoration as BoxDecoration).color == AppColors.primary);
    expect(navy, findsNothing);
    await tester.tap(find.byTooltip('Pengumuman, ada yang baru'));
    expect(tapped, isTrue);
    await tester.pumpWidget(wrap(HomeHeader(greeting: 'Hai', hasNew: false, onBell: () {})));
    expect(find.byTooltip('Pengumuman'), findsOneWidget);
    expect(tester.getSize(find.byType(IconButton)).height, greaterThanOrEqualTo(48));
  });

  test('homeGreeting memakai nama depan; nama kosong tanpa koma', () {
    final night = DateTime(2026, 1, 1, 21);
    expect(firstName('Budi Mahasiswa'), 'Budi');
    expect(firstName(null), '');
    expect(firstName('   '), '');
    expect(homeGreeting(night, 'Budi Mahasiswa'), 'Selamat malam, Budi!');
    expect(homeGreeting(night, null), 'Selamat malam!');
  });

  test('greetingFor mengikuti jam lokal', () {
    expect(greetingFor(DateTime(2026, 1, 1, 7)), 'Selamat pagi');
    expect(greetingFor(DateTime(2026, 1, 1, 12)), 'Selamat siang');
    expect(greetingFor(DateTime(2026, 1, 1, 16)), 'Selamat sore');
    expect(greetingFor(DateTime(2026, 1, 1, 21)), 'Selamat malam');
    expect(greetingFor(DateTime(2026, 1, 1, 2)), 'Selamat malam');
  });

  test('staggerDelay: 40 ms per item, maksimal 8 item', () {
    expect(staggerDelay(0), 0);
    expect(staggerDelay(2), closeTo(80 / AppMotion.pageEnter.inMilliseconds, 1e-9));
    expect(staggerDelay(20), staggerDelay(8));
  });

  testWidgets('SkeletonBox diam saat gerak dikurangi', (tester) async {
    await tester.pumpWidget(wrap(const SkeletonBox(width: 100, height: 12), reduceMotion: true));
    expect(find.byType(Shimmer), findsNothing);
  });

  testWidgets('PrimaryButton setinggi ≥ 52 dan tetap ElevatedButton', (tester) async {
    await tester.pumpWidget(wrap(PrimaryButton(label: 'Simpan', onPressed: () {})));
    expect(find.byType(ElevatedButton), findsOneWidget);
    expect(tester.getSize(find.byType(ElevatedButton)).height, greaterThanOrEqualTo(52));
  });

  testWidgets('EmptyState memakai TonalIcon besar', (tester) async {
    await tester.pumpWidget(wrap(const EmptyState(title: 'Kosong', description: 'Belum ada data.')));
    expect(tester.widget<TonalIcon>(find.byType(TonalIcon)).size, 64);
    expect(find.byIcon(Icons.inbox_rounded), findsOneWidget);
  });

  testWidgets('ProfileHeader: avatar 96 di tengah, nama di bawahnya, "Ganti foto" tetap ada', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(400, 800);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ChangeNotifierProvider(create: (_) => AuthProvider(), child: wrap(const ProfileHeader(name: 'Budi Mahasiswa', roleLabel: 'Mahasiswa'))));
    final avatar = find.byType(ProfileAvatar);
    expect(tester.widget<ProfileAvatar>(avatar).size, 96);
    final name = find.text('Budi Mahasiswa');
    expect(tester.getTopLeft(name).dy, greaterThan(tester.getBottomLeft(avatar).dy));
    expect(tester.getCenter(name).dx, closeTo(tester.getCenter(avatar).dx, 1));
    expect(tester.getCenter(avatar).dx, closeTo(200, 1));
    expect(find.text('Ganti foto'), findsOneWidget);
  });

  testWidgets('ProfileInfoRow: ikon tonal, label kecil di atas nilai', (tester) async {
    await tester.pumpWidget(wrap(const ProfileInfoRow(icon: Icons.mail_outline_rounded, label: 'Email', value: 'budi@polmed.ac.id')));
    expect(find.byIcon(Icons.mail_outline_rounded), findsOneWidget);
    final label = find.text('Email');
    final value = find.text('budi@polmed.ac.id');
    expect(tester.getBottomLeft(label).dy, lessThanOrEqualTo(tester.getTopLeft(value).dy));
    expect(tester.getTopLeft(label).dx, tester.getTopLeft(value).dx);
    expect(find.ancestor(of: value, matching: find.byType(ListRow)), findsOneWidget);
  });

  testWidgets('ProfileMenuTile memakai TonalIcon sesuai tone; destructive menjadi danger', (tester) async {
    await tester.pumpWidget(wrap(Column(children: [
      ProfileMenuTile(icon: Icons.lock_reset_rounded, title: 'Ganti Password', tone: Tone.gold, onTap: () {}),
      ProfileMenuTile(icon: Icons.logout_rounded, title: 'Keluar', destructive: true, onTap: () {}),
    ])));
    final icons = tester.widgetList<TonalIcon>(find.byType(TonalIcon)).toList();
    expect(icons.map((t) => t.tone), [Tone.gold, Tone.danger]);
    expect(boxColor(tester, find.byType(TonalIcon).first), AppColors.goldSoft);
  });
}
