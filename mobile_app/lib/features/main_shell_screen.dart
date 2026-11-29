import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import 'student/home_screen.dart';
import 'student/courses_screen.dart';
import 'student/profile_screen.dart';
import 'lecturer/lecturer_home_screen.dart';
import 'lecturer/lecturer_courses_screen.dart';
import 'lecturer/lecturer_profile_screen.dart';

class MainShellScreen extends StatefulWidget {
  const MainShellScreen({super.key});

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
    final pages = role == 'lecturer'
        ? const [LecturerHomeScreen(), LecturerCoursesScreen(), LecturerProfileScreen()]
        : const [HomeScreen(), CoursesScreen(), ProfileScreen()];

    return Scaffold(
      body: pages[index],
      bottomNavigationBar: NavigationBar(
        selectedIndex: index,
        onDestinationSelected: (value) => setState(() => index = value),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_outlined), label: 'Home'),
          NavigationDestination(icon: Icon(Icons.menu_book_outlined), label: 'Courses'),
          NavigationDestination(icon: Icon(Icons.person_outline), label: 'Profile'),
        ],
      ),
    );
  }
}
