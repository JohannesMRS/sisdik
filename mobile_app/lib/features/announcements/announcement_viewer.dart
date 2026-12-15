import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';
import '../../providers/auth_provider.dart';

/// Siapa yang sedang melihat: menentukan tombol buat/ubah/hapus dan pilihan sasaran.
class AnnouncementViewer {
  final String role;
  final String userId;
  final bool isDepartmentAdmin;
  const AnnouncementViewer({required this.role, required this.userId, required this.isDepartmentAdmin});

  bool get canCreate => role == 'admin' || role == 'lecturer';

  /// Pembuat boleh mengubah; hapus juga untuk admin (server tetap memeriksa cakupan).
  bool canEdit(Map<String, dynamic> item) => item['authorId']?.toString() == userId;
  bool canDelete(Map<String, dynamic> item) => canEdit(item) || role == 'admin';

  static AnnouncementViewer of(BuildContext context) {
    try {
      final auth = Provider.of<AuthProvider>(context, listen: false);
      return AnnouncementViewer(
        role: auth.user?['role']?.toString() ?? 'student',
        userId: auth.user?['id']?.toString() ?? '',
        isDepartmentAdmin: auth.isDepartmentAdmin,
      );
    } on ProviderNotFoundException {
      return const AnnouncementViewer(role: 'student', userId: '', isDepartmentAdmin: false);
    }
  }
}
