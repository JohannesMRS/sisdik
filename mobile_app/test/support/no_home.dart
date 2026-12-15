import 'package:mobile_app/services/home_service.dart';

/// Beranda tanpa jadwal/pengumuman/agenda agar tes Beranda lama tidak memanggil server.
class NoHome extends HomeService {
  @override
  Future<Map<String, dynamic>> getHome() async => {'today': '2026-12-15', 'todaySchedule': [], 'announcements': [], 'events': []};
}
