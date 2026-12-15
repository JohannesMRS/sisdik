import 'package:mobile_app/services/announcement_service.dart';

/// Pengumuman kelas kosong agar tes detail kelas tidak memanggil server.
class NoAnnouncements extends AnnouncementService {
  @override
  Future<List<dynamic>> forClass(String classId) async => [];
}
