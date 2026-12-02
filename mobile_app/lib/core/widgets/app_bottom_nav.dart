import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

/// Tab bawaan mahasiswa dan dosen.
const defaultNavDestinations = [
  NavigationDestination(icon: Icon(Icons.home_rounded), label: 'Home'),
  NavigationDestination(icon: Icon(Icons.menu_book_rounded), label: 'Courses'),
  NavigationDestination(icon: Icon(Icons.person_rounded), label: 'Profile'),
];

/// Navigasi bawah tiga tab; admin memakai `destinations` sendiri (Home · Kelola · Profil).
class AppBottomNav extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;
  final List<NavigationDestination> destinations;

  const AppBottomNav({
    super.key,
    required this.currentIndex,
    required this.onTap,
    this.destinations = defaultNavDestinations,
  });

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(border: Border(top: BorderSide(color: AppColors.border))),
    child: NavigationBarTheme(
      data: NavigationBarThemeData(
        backgroundColor: AppColors.surface,
        indicatorColor: AppColors.primaryLight,
        height: 68,
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => AppText.navigation.copyWith(
            color: states.contains(WidgetState.selected) ? AppColors.primary : AppColors.textSecondary,
          ),
        ),
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            color: states.contains(WidgetState.selected) ? AppColors.primary : AppColors.textSecondary,
          ),
        ),
      ),
      child: NavigationBar(
        selectedIndex: currentIndex,
        onDestinationSelected: onTap,
        elevation: 0,
        destinations: destinations,
      ),
    ),
  );
}
