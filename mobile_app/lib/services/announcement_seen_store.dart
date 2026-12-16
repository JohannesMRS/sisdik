import 'package:shared_preferences/shared_preferences.dart';

/// Waktu terakhir pengguna membuka Pengumuman, disimpan lokal per akun (tanpa backend).
class AnnouncementSeenStore {
  static String _key(String userId) => 'announcements.lastSeenAt.$userId';

  Future<DateTime?> lastSeen(String userId) async {
    try {
      final value = (await SharedPreferences.getInstance()).getString(_key(userId));
      return value == null ? null : DateTime.tryParse(value);
    } catch (_) {
      // Penyimpanan tidak tersedia: anggap belum pernah dibuka.
      return null;
    }
  }

  Future<void> markSeen(String userId, DateTime at) async {
    try {
      await (await SharedPreferences.getInstance()).setString(_key(userId), at.toUtc().toIso8601String());
    } catch (_) {
      // Gagal menyimpan tidak menghalangi membuka Pengumuman.
    }
  }
}

/// True bila ada pengumuman yang dibuat setelah kunjungan terakhir.
bool hasNewAnnouncement(List announcements, DateTime? lastSeen) {
  DateTime? latest;
  for (final item in announcements) {
    final created = DateTime.tryParse((item as Map)['createdAt']?.toString() ?? '');
    if (created != null && (latest == null || created.isAfter(latest))) latest = created;
  }
  if (latest == null) return false;
  return lastSeen == null || latest.isAfter(lastSeen);
}
