import 'package:flutter/material.dart';

/// Tab bawaan mahasiswa dan dosen. Tab aktif: ikon terisi; tidak aktif: ikon outline.
const defaultNavDestinations = [
  NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home_rounded), label: 'Home'),
  NavigationDestination(icon: Icon(Icons.menu_book_outlined), selectedIcon: Icon(Icons.menu_book_rounded), label: 'Courses'),
  NavigationDestination(icon: Icon(Icons.person_outline_rounded), selectedIcon: Icon(Icons.person_rounded), label: 'Profile'),
];

/// Navigasi bawah tiga tab; admin memakai `destinations` sendiri (Home · Kelola · Profil).
/// Gaya (indikator pil navy muda, label selalu tampil) berasal dari `navigationBarTheme`.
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
    // Bayangan lembut ke atas menggantikan garis tepi (Soft UI).
    decoration: const BoxDecoration(boxShadow: [BoxShadow(color: Color(0x0F0F172A), blurRadius: 12, offset: Offset(0, -2))]),
    child: NavigationBar(
      selectedIndex: currentIndex,
      onDestinationSelected: onTap,
      destinations: destinations,
    ),
  );
}
