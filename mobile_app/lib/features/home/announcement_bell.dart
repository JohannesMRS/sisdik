import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../../core/widgets/profile_avatar.dart';
import '../../providers/auth_provider.dart';
import '../main_shell_screen.dart';
import '../../services/announcement_seen_store.dart';

/// Status lonceng Beranda: daftar pengumuman dari `HomeInfoSection` dibandingkan dengan kunjungan terakhir.
mixin AnnouncementBell<T extends StatefulWidget> on State<T> {
  AnnouncementSeenStore get seenStore;
  List<dynamic> _announcements = const [];
  DateTime? _lastSeen;
  bool _seenLoaded = false;

  bool get hasNewAnnouncements => _seenLoaded && hasNewAnnouncement(_announcements, _lastSeen);

  String get _userId => (context.read<AuthProvider>().user?['identifier'] ?? '').toString();

  /// Dipanggil `HomeInfoSection.onAnnouncements` setiap kali data Beranda dimuat.
  Future<void> onAnnouncements(List<dynamic> items) async {
    final lastSeen = await seenStore.lastSeen(_userId);
    if (!mounted) return;
    setState(() { _announcements = items; _lastSeen = lastSeen; _seenLoaded = true; });
  }

  Future<void> openAnnouncements() async {
    final now = DateTime.now().toUtc();
    await seenStore.markSeen(_userId, now);
    if (mounted) setState(() => _lastSeen = now);
    if (mounted) await context.push('/announcements');
  }

  /// Avatar 40 di kepala Beranda; diketuk membuka tab Profil (indeks 2 untuk semua peran).
  Widget headerAvatar(AuthProvider auth) {
    final name = auth.user?['name']?.toString();
    return Semantics(
      button: true,
      label: 'Buka profil',
      excludeSemantics: true,
      child: InkResponse(
        radius: 26,
        onTap: () => MainShellScope.maybeOf(context)?.selectTab(2),
        child: SizedBox(width: 48, height: 48, child: Center(child: ProfileAvatar(name: name, photo: auth.photoBytes, size: 40))),
      ),
    );
  }
}
