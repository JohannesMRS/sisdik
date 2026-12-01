# Phase 6 — Testing & Security Validation

**Tujuan:** membuktikan bahwa CIA Triad, biometric, dan kriptografi benar-benar bekerja, dan menyiapkan materi demonstrasi.
**Prasyarat:** Phase 1–5 ✅.

## Tugas
- [x] Test otomatis backend (`jest` + `supertest`) untuk matriks di bawah (database uji terpisah `sisdik_test`). — `tests/db/security.db.test.js` (23 test: login, JWT, revokasi, Argon2id, confidentiality, integrity, SQL injection, SHA-256, audit) + `tests/db/lecturer.db.test.js`; `npm test` menjalankan migrasi otomatis ke `sisdik_test` dan me-rollback data. Baris Availability (backup/restore, PostgreSQL mati di aplikasi) dikerjakan terpisah.
- [x] Skrip backup `scripts/backup.sh`, restore `scripts/restore.sh`, contoh `cron` mingguan (D-18). — Backup ke `/mnt/data/Polmed/mobiledev/database_backup` (partisi lain), restore dijaga hanya ke `*_restore_test` dan membandingkan jumlah baris; `restore.sh` sebelumnya salah nama tabel (`submissions`).
- [x] Uji restore ke `sisdik_restore_test` dan catat hasilnya. — 2026-12-02: backup `sisdik-20261202-011405.dump` (58 KB) + `uploads-…tar.gz` (4 PDF) di-restore; jumlah baris 9 tabel utama identik dengan sumber (hasil di `docs/security-design.md`).
- [x] Lengkapi `docs/security-design.md` (pemetaan fitur ke CIA/Biometric/Cryptography, keterbatasan, hasil uji). — Bagian 5 (hasil demo HP) diisi setelah langkah 6.
- [x] Lengkapi `docs/api-documentation.md` (semua status ✅, contoh request/response).
- [x] Skenario demo tertulis (urutan langkah + akun demo) di `README.md`.
- [x] Pembersihan: hapus kode mati, `console.log` sisa, dan cek tidak ada rahasia di riwayat git. — 2026-12-02: 9 file prototipe/placeholder tak terpakai, file nyasar `ql -d postgres …`, dan `.screenshots/` dihapus; `console.log` tersisa hanya pesan start server. Riwayat semua branch: tidak pernah ada `.env`, upload, backup, private key, atau token; `JWT_SECRET`/URL DB yang ter-commit hanya placeholder.
- [x] `flutter analyze` bersih dan `flutter test` minimal untuk validator dan parsing model. — Logika dipindah ke `lib/core/validators.dart` dan `lib/core/formatters.dart`; 20 test Flutter lulus. Ikut diperbaiki: nama file upload non-ASCII rusak/unduhan 500 (backend `utils/filename.js`), jadwal tampil nama hari, aturan password `Tidak sama dengan NIM/NIP`, deadline form ubah tugas tampil waktu lokal.

## Matriks Pengujian
| Area | Skenario | Hasil yang diharapkan |
|---|---|---|
| Login | Kredensial benar / salah | Token / `INVALID_CREDENTIALS` seragam |
| JWT | Tanpa token, rusak, kedaluwarsa, `alg: none`, payload diubah | 401 |
| Revokasi | Pakai token setelah logout atau ganti password | 401 `TOKEN_REVOKED` |
| Password | Hash di DB `$argon2id$`; dua user dengan password sama punya hash berbeda | Lolos |
| Password | Kebijakan, password lama salah, force change | Sesuai D-02/D-03 |
| Role | Mahasiswa → `/lecturer/*`, dosen → `/student/*` | 403 |
| Confidentiality | Mahasiswa A akses course/assignment/submission mahasiswa B lewat ID | 404 |
| Confidentiality | Dosen A akses MK/tugas/file dosen B | 404 |
| Integrity | Kirim `gpa`, `role`, `userId`, `identifier` pada body request mana pun | Diabaikan/ditolak, data tidak berubah |
| Integrity | SQL injection pada login, parameter ID, judul tugas | Tidak berpengaruh |
| Integrity | Upload `.exe`, file palsu berekstensi pdf, > 10 MB, setelah deadline | Ditolak |
| Integrity | SHA-256 file unduhan = SHA-256 saat upload | Cocok |
| Biometric | Alur Phase 5 (aktif, login, nonaktif, ganti password) | Sesuai goals Phase 5 |
| Availability | Backup → hapus data → restore → jumlah baris cocok | Lolos |
| Availability | PostgreSQL dimatikan | 503 generik, aplikasi menampilkan error state |
| Audit | Event pada D-17 muncul di `audit_logs` tanpa data sensitif | Lolos |

## Goals
- [x] Semua skenario matriks lulus (otomatis atau manual terdokumentasi). — Otomatis: `npm test` 86/86 (bukti per baris di `docs/security-design.md` bagian 1). Manual: uji restore (bagian 2), biometric Phase 5 (bagian 4), PostgreSQL dimatikan di HP 2026-12-02 (bagian 5).
- [x] `npm test` hijau dan bisa dijalankan dari database kosong. — 2026-12-02: `sisdik_test` di-drop dan dibuat ulang (0 tabel), `npm test` memigrasi otomatis dan 85/85 lulus.
- [x] Backup mingguan terjadwal, tersimpan di lokasi berbeda dari database utama, dan restore terbukti berhasil. — cron Minggu 20:00 terpasang (dikonfirmasi pengguna 2026-12-02), lokasi partisi lain, uji restore identik.
- [x] `docs/security-design.md` memuat pemetaan fitur → prinsip keamanan beserta bukti uji.
- [x] Skenario demo dijalankan penuh sekali dari awal sampai akhir di HP fisik tanpa error. — 2026-12-02, Infinix X6858: langkah 1–10 `README.md` lancar tanpa error (dilaporkan pengguna).
- [x] Repo bersih: tidak ada `.env`, file upload, atau backup yang ter-commit. — Dicek 2026-12-02: tidak ada di riwayat maupun file ter-track; `.env` dan `uploads/*` di-ignore.

## Di luar scope
Penetration test profesional, HTTPS/hosting publik, CI/CD.