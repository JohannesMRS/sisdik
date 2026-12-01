/// Parsing dan format data API untuk tampilan.
library;

const _dayNames = [
  'Senin',
  'Selasa',
  'Rabu',
  'Kamis',
  'Jumat',
  'Sabtu',
  'Minggu',
];

/// Waktu dari API (ISO 8601, UTC; deadline, submittedAt, changedAt) ke waktu lokal; null bila kosong/tidak valid.
DateTime? parseDeadline(Object? value) =>
    DateTime.tryParse(value?.toString() ?? '')?.toLocal();

String _twoDigits(int value) => value.toString().padLeft(2, '0');

/// Format tanggal saja, mis. 8/12/2026; '-' bila tidak valid.
String formatDate(DateTime? value) =>
    value == null ? '-' : '${value.day}/${value.month}/${value.year}';

/// Format tanggal dan jam, mis. 8/12/2026 16:59; '-' bila tidak valid.
String formatDateTime(DateTime? value) => value == null
    ? '-'
    : '${formatDate(value)} ${value.hour}:${_twoDigits(value.minute)}';

/// IPK dua angka desimal; '0.00' bila tidak valid.
String formatGpa(Object? value) =>
    (double.tryParse(value?.toString() ?? '') ?? 0).toStringAsFixed(2);

/// 1 = Senin ... 7 = Minggu (sesuai kolom day_of_week); selain itu ditampilkan apa adanya.
String dayName(Object? dayOfWeek) {
  final day = int.tryParse(dayOfWeek?.toString() ?? '');
  if (day == null || day < 1 || day > 7) return dayOfWeek?.toString() ?? '-';
  return _dayNames[day - 1];
}

/// Jam tanpa detik, mis. 08:00:00 → 08:00.
String formatTime(Object? value) {
  final text = value?.toString() ?? '';
  final match = RegExp(r'^(\d{1,2}):(\d{2})').firstMatch(text);
  return match == null
      ? (text.isEmpty ? '-' : text)
      : '${match.group(1)!.padLeft(2, '0')}:${match.group(2)}';
}

/// Satu baris jadwal, mis. "Senin · 08:00–09:40 · A101".
/// Menerima kunci camelCase (API dosen) maupun snake_case (API mahasiswa).
String formatSchedule(Map<dynamic, dynamic> schedule) {
  final day = schedule['dayOfWeek'] ?? schedule['day_of_week'];
  final start = schedule['startTime'] ?? schedule['start_time'];
  final end = schedule['endTime'] ?? schedule['end_time'];
  final room = schedule['room'];
  return '${dayName(day)} · ${formatTime(start)}–${formatTime(end)} · ${room ?? '-'}';
}

const _fallbackFilename = 'pengumpulan.bin';

/// Nama file dari header Content-Disposition: utamakan filename*=UTF-8''…, lalu filename="…".
/// Hasilnya dibersihkan dari path agar aman disimpan di folder aplikasi.
String filenameFromContentDisposition(String? header) {
  final value = header ?? '';
  String? name;
  final extended = RegExp(
    r"filename\*=UTF-8''([^;]+)",
    caseSensitive: false,
  ).firstMatch(value);
  if (extended != null) {
    try {
      name = Uri.decodeComponent(extended.group(1)!.trim());
    } on ArgumentError {
      name = null;
    }
  }
  name ??= RegExp(
    r'filename="([^"]*)"',
    caseSensitive: false,
  ).firstMatch(value)?.group(1);
  return safeFilename(name);
}

/// Buang komponen path dan karakter kontrol; nama kosong/"."/".." diganti nama cadangan.
String safeFilename(String? name) {
  final base = (name ?? '')
      .split(RegExp(r'[/\\]'))
      .last
      .replaceAll(RegExp(r'[\x00-\x1f\x7f]'), '')
      .trim();
  if (base.isEmpty || base == '.' || base == '..') return _fallbackFilename;
  return base;
}
