import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

/// Tab bawaan mahasiswa dan dosen. Tab aktif: ikon terisi; tidak aktif: ikon outline.
const defaultNavDestinations = [
  NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home_rounded), label: 'Home'),
  NavigationDestination(icon: Icon(Icons.menu_book_outlined), selectedIcon: Icon(Icons.menu_book_rounded), label: 'Courses'),
  NavigationDestination(icon: Icon(Icons.person_outline_rounded), selectedIcon: Icon(Icons.person_rounded), label: 'Profile'),
];

/// Navigasi bawah tiga tab; admin memakai `destinations` sendiri (Home · Kelola · Profil).
/// Gaya (tanpa indikator pil, warna aktif navy) berasal dari `navigationBarTheme`.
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
    decoration: const BoxDecoration(border: Border(top: BorderSide(color: AppColors.hairline))),
    child: NavigationBar(
      selectedIndex: currentIndex,
      onDestinationSelected: onTap,
      destinations: destinations,
    ),
  );
}
