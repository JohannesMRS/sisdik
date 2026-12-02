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

const gpaInvalidMessage = 'IPK harus angka 0.00–4.00.';

/// Ubah teks IPK menjadi angka; koma diterima sebagai pemisah desimal (keyboard HP Indonesia).
double? parseGpa(String input) => double.tryParse(input.trim().replaceAll(',', '.'));

/// IPK wajib angka 0–4.
String? validateGpa(String input) {
  final value = parseGpa(input);
  // double.tryParse menerima 'NaN'; NaN lolos perbandingan < dan > sehingga dicek khusus.
  return value == null || value.isNaN || value < 0 || value > 4 ? gpaInvalidMessage : null;
}

/// Teks wajib diisi (spasi saja dianggap kosong).
String? validateRequiredText(String input, String label) =>
    input.trim().isEmpty ? '$label wajib diisi.' : null;
