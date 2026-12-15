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

/// IPK dua angka desimal; '-' bila belum ada (belum ada nilai yang disahkan).
String formatGpa(Object? value) {
  final parsed = double.tryParse(value?.toString() ?? '');
  return parsed == null ? '-' : parsed.toStringAsFixed(2);
}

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

/// Inisial maks 2 huruf dari kata pertama & terakhir nama; kosong/null → '?'.
String initials(String? name) {
  final words = (name ?? '').trim().split(RegExp(r'\s+')).where((word) => word.isNotEmpty).toList();
  if (words.isEmpty) return '?';
  final first = words.first[0];
  final last = words.length > 1 ? words.last[0] : '';
  return (first + last).toUpperCase();
}

/// Sapaan menurut jam lokal: 04–10 pagi, 11–14 siang, 15–17 sore, selain itu malam.
String greeting(DateTime now) {
  final hour = now.hour;
  if (hour >= 4 && hour < 11) return 'Selamat pagi';
  if (hour >= 11 && hour < 15) return 'Selamat siang';
  if (hour >= 15 && hour < 18) return 'Selamat sore';
  return 'Selamat malam';
}

/// Ukuran file mudah dibaca: B, KB, MB (satu desimal).
String formatFileSize(Object? bytes) {
  final value = int.tryParse(bytes?.toString() ?? '');
  if (value == null || value < 0) return '-';
  if (value < 1024) return '$value B';
  if (value < 1024 * 1024) return '${(value / 1024).toStringAsFixed(1)} KB';
  return '${(value / (1024 * 1024)).toStringAsFixed(1)} MB';
}

/// Label jenis perubahan password dari API (`forced_change`, `self_change`, `admin_reset`).
String passwordChangeLabel(Object? type) => switch (type?.toString()) {
  'forced_change' => 'Ganti password awal',
  'self_change' => 'Ganti password',
  'admin_reset' => 'Reset oleh admin',
  final other => other ?? '-',
};

/// Skor tugas dengan koma desimal Indonesia: 87.5 → "87,5", 90 → "90".
String formatScore(Object? score) {
  final value = score is num ? score.toDouble() : double.tryParse(score?.toString() ?? '');
  if (value == null) return '-';
  final text = value == value.roundToDouble() ? value.toInt().toString() : value.toStringAsFixed(1);
  return text.replaceAll('.', ',');
}

/// Teks skor dari pengguna ("87,5" atau "87.5") → angka 0–100 dengan maksimal satu desimal; selain itu `null`.
double? parseScore(String input) {
  final text = input.trim().replaceAll(',', '.');
  if (!RegExp(r'^\d{1,3}(\.\d)?$').hasMatch(text)) return null;
  final value = double.parse(text);
  return value <= 100 ? value : null;
}

const _monthShort = ['Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun', 'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des'];
const _monthLong = ['Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni', 'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember'];

/// Label jenis agenda kalender akademik.
const eventKindLabels = {'kuliah': 'Perkuliahan', 'uts': 'UTS', 'uas': 'UAS', 'libur': 'Libur', 'lainnya': 'Agenda'};

/// Rentang tanggal agenda (teks YYYY-MM-DD): "1 Sep", "12–16 Okt", "30 Des–2 Jan"; '-' bila tidak valid.
String formatDateRange(Object? startsOn, Object? endsOn) {
  final start = DateTime.tryParse(startsOn?.toString() ?? '');
  final end = DateTime.tryParse(endsOn?.toString() ?? '') ?? start;
  if (start == null || end == null) return '-';
  String day(DateTime d) => '${d.day} ${_monthShort[d.month - 1]}';
  if (start == end) return day(start);
  if (start.year == end.year && start.month == end.month) return '${start.day}–${day(end)}';
  return '${day(start)}–${day(end)}';
}

/// "Oktober 2088" dari tanggal YYYY-MM-DD; '-' bila tidak valid.
String formatMonthYear(Object? date) {
  final value = DateTime.tryParse(date?.toString() ?? '');
  return value == null ? '-' : '${_monthLong[value.month - 1]} ${value.year}';
}

/// No. WA `62…` → "+62 812-3456-7890"; '-' bila kosong.
String formatPhone(Object? phone) {
  final value = phone?.toString() ?? '';
  if (value.isEmpty) return '-';
  if (!value.startsWith('62') || value.length < 8) return value;
  final rest = value.substring(2);
  final parts = [rest.substring(0, 3), rest.substring(3, 7), if (rest.length > 7) rest.substring(7)];
  return '+62 ${parts.join('-')}';
}

/// Nama dengan gelar: "Dr. Budi, S.Kom., M.Kom."; bagian kosong dilewati.
String displayNameWithTitle(Object? prefix, Object? name, Object? suffix) {
  final pre = prefix?.toString().trim() ?? '';
  final post = suffix?.toString().trim() ?? '';
  final base = [if (pre.isNotEmpty) pre, name?.toString() ?? ''].join(' ');
  return post.isEmpty ? base : '$base, $post';
}

String genderLabel(Object? gender) => switch (gender) { 'L' => 'Laki-laki', 'P' => 'Perempuan', _ => '-' };
