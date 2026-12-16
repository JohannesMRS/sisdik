import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/widgets/app_bottom_nav.dart';
import '../providers/auth_provider.dart';
import 'student/home_screen.dart';
import 'student/courses_screen.dart';
import 'student/profile_screen.dart';
import 'lecturer/lecturer_home_screen.dart';
import 'lecturer/lecturer_courses_screen.dart';
import 'lecturer/lecturer_profile_screen.dart';
import 'admin/admin_home_screen.dart';
import 'admin/admin_manage_screen.dart';
import '../services/admin_service.dart';
import '../services/student_service.dart';

/// Tab admin: Home · Kelola · Profil.
const adminNavDestinations = [
  NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home_rounded), label: 'Home'),
  NavigationDestination(icon: Icon(Icons.dashboard_outlined), selectedIcon: Icon(Icons.dashboard_rounded), label: 'Kelola'),
  NavigationDestination(icon: Icon(Icons.person_outline_rounded), selectedIcon: Icon(Icons.person_rounded), label: 'Profil'),
];

/// Memberi layar di dalam shell cara berpindah tab (mis. avatar Beranda → Profil).
class MainShellScope extends InheritedWidget {
  final ValueChanged<int> selectTab;
  const MainShellScope({super.key, required this.selectTab, required super.child});

  static MainShellScope? maybeOf(BuildContext context) => context.dependOnInheritedWidgetOfExactType<MainShellScope>();

  @override
  bool updateShouldNotify(MainShellScope oldWidget) => false;
}

class MainShellScreen extends StatefulWidget {
  // Dapat diganti saat pengujian (hanya dipakai tab admin).
  final AdminService? adminService;
  final StudentService? profileService;
  const MainShellScreen({super.key, this.adminService, this.profileService});

  @override
  State<MainShellScreen> createState() => _MainShellScreenState();
}

class _MainShellScreenState extends State<MainShellScreen> {
  int index = 0;
  String role = 'student';

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    try {
      final authProvider = Provider.of<AuthProvider>(context);
      role = authProvider.user?['role']?.toString() ?? 'student';
    } catch (_) {
      role = 'student';
    }
  }

  @override
  Widget build(BuildContext context) {
    final List<Widget> pages = switch (role) {
      'admin' => [
          AdminHomeScreen(service: widget.adminService, profileService: widget.profileService),
          AdminManageScreen(service: widget.adminService),
          LecturerProfileScreen(service: widget.profileService, roleLabel: 'Admin', identifierLabel: 'ID Admin'),
        ],
      'lecturer' => const [LecturerHomeScreen(), LecturerCoursesScreen(), LecturerProfileScreen()],
      _ => const [HomeScreen(), CoursesScreen(), ProfileScreen()],
    };

    return Scaffold(
      body: MainShellScope(selectTab: (value) => setState(() => index = value), child: pages[index]),
      bottomNavigationBar: AppBottomNav(
        currentIndex: index,
        onTap: (value) => setState(() => index = value),
        destinations: role == 'admin' ? adminNavDestinations : defaultNavDestinations,
      ),
    );
  }
}
