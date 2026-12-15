/// Validasi input di sisi aplikasi. Backend tetap memvalidasi ulang; ini hanya untuk umpan balik cepat.
library;

const loginRequiredMessage = 'NIM/NIP dan password wajib diisi.';
const identifierRequiredMessage = 'NIM/NIP wajib diisi.';

String? validateLogin(String identifier, String password) =>
    identifier.trim().isEmpty || password.isEmpty ? loginRequiredMessage : null;

String? validateIdentifier(String identifier) =>
    identifier.trim().isEmpty ? identifierRequiredMessage : null;

/// Aturan password baru, selaras dengan kebijakan backend (D-02).
class PasswordRules {
  final bool minLength;
  final bool maxLength;
  final bool hasLetterAndNumber;
  final bool differsFromCurrent;
  final bool differsFromIdentifier;

  const PasswordRules({
    required this.minLength,
    required this.maxLength,
    required this.hasLetterAndNumber,
    required this.differsFromCurrent,
    required this.differsFromIdentifier,
  });

  factory PasswordRules.check(
    String newPassword, {
    required String currentPassword,
    String? identifier,
  }) {
    return PasswordRules(
      minLength: newPassword.length >= 8,
      maxLength: newPassword.length <= 72,
      hasLetterAndNumber:
          RegExp(r'[A-Za-z]').hasMatch(newPassword) &&
          RegExp(r'[0-9]').hasMatch(newPassword),
      differsFromCurrent:
          newPassword.isNotEmpty && newPassword != currentPassword,
      differsFromIdentifier:
          newPassword.isNotEmpty &&
          (identifier == null || newPassword != identifier.trim()),
    );
  }

  bool get allMet =>
      minLength &&
      maxLength &&
      hasLetterAndNumber &&
      differsFromCurrent &&
      differsFromIdentifier;
}

/// Validasi form tugas dosen sebelum dikirim.
String? validateAssignmentForm(String title, DateTime? deadline) {
  if (title.trim().isEmpty) return 'Judul wajib diisi.';
  if (deadline == null) return 'Deadline wajib dipilih.';
  return null;
}

/// Teks wajib diisi (spasi saja dianggap kosong).
String? validateRequiredText(String input, String label) =>
    input.trim().isEmpty ? '$label wajib diisi.' : null;

/// Email profil: kosong boleh (berarti dihapus); selain itu format sederhana nama@domain.tld.
String? validateEmail(String value) {
  final text = value.trim();
  if (text.isEmpty) return null;
  final ok = text.length <= 120 && RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(text);
  return ok ? null : 'Format email tidak valid.';
}

/// No. WA: kosong boleh; 08…/+62…/62… dinormalisasi seperti server lalu 10–15 digit.
String? validatePhone(String value) {
  var digits = value.replaceAll(RegExp(r'[\s.\-()]'), '');
  if (digits.isEmpty) return null;
  if (digits.startsWith('+')) digits = digits.substring(1);
  if (digits.startsWith('0')) digits = '62${digits.substring(1)}';
  return RegExp(r'^62\d{8,13}$').hasMatch(digits) ? null : 'Nomor WA tidak valid.';
}
