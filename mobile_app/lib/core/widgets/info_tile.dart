import 'package:flutter/material.dart';
import 'key_value.dart';

/// Pembungkus lama untuk pasangan label + nilai (NIM, Prodi, IPK, NIP).
/// Sekarang dirender sebagai [KeyValue] tanpa kotak ikon; `icon` tetap diterima agar pemanggil tidak berubah.
class InfoTile extends StatelessWidget {
  final String label;
  final String value;
  final IconData? icon;

  const InfoTile({super.key, required this.label, required this.value, this.icon});

  @override
  Widget build(BuildContext context) => KeyValue(label: label, value: value);
}
