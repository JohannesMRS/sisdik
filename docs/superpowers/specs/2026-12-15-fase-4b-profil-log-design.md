# Fase 4B — Profil diperluas, log aktivitas, dan peringatan keamanan

## Tujuan
Melengkapi profil semua pengguna supaya mahasiswa dan dosen bisa saling menghubungi lewat jalur resmi. Pengguna juga bisa memeriksa sendiri aktivitas akunnya, dan admin bisa melihat tanda-tanda penyalahgunaan akun di cakupannya. Ini fase terakhir dari rencana awal.

## Sasaran
1. **Profil diperluas** untuk mahasiswa, dosen, dan admin: gelar (khusus dosen), jenis kelamin, bio, email, dan no. WA. "Username" dosen adalah NIP: hanya ditampilkan, tidak ada kolom baru.
2. **Siapa yang mengisi apa:**
   - Pemilik akun mengisi sendiri bio, email, dan no. WA.
   - Admin mengisi gelar dan jenis kelamin (data resmi), dan juga bisa mengoreksi email/WA.
3. **Kontak terbatas per hubungan.** Email dan WA hanya terlihat oleh:
   - pemiliknya;
   - admin dalam cakupannya;
   - dosen pengampu kelas yang diikuti mahasiswa dan dosen wali rombelnya (keduanya bisa melihat kontak mahasiswa itu, dan sebaliknya).
   Orang lain hanya melihat nama, gelar, jenis kelamin, dan bio.
4. **Log aktivitas pribadi** (Profil → "Aktivitas akun"):
   - Isinya kejadian keamanan (login berhasil/gagal beserta IP, logout, ganti password, wajah/biometrik) dan akademik (kirim tugas, presensi, dan perubahan nilai untuk dosen).
   - Mencakup 90 hari terakhir, berhalaman, terbaru di atas.
5. **Peringatan keamanan untuk admin:**
   - Login gagal berulang: ≥ 5 kali dalam 15 menit pada satu akun atau satu IP.
   - Percobaan login ke akun nonaktif.
   - Kode presensi salah sampai terkunci.
   - Department admin melihat semuanya; program admin hanya akun di prodinya. Peringatan dari IP tanpa akun yang jelas hanya terlihat oleh department admin.

## Bukan sasaran
- Peringatan ACCESS_DENIED, error 500, dan cek data akademik (tidak dipilih pengguna).
- Notifikasi push/email ke admin.
- Verifikasi email atau WA (OTP).
- Fitur "lupa password via email".
- Pengguna mengatur sendiri siapa yang boleh melihat kontaknya.
- Ekspor log.

## Anti-sasaran
- Kontak bocor ke mahasiswa lain atau ke dosen yang tidak punya hubungan dengan mahasiswa itu.
- Log aktivitas menampilkan metadata sensitif: hash, token, skor wajah mentah, atau isi kode presensi.
- Admin prodi melihat peringatan akun dari prodi lain.
- Halaman peringatan menjadi lambat karena memindai seluruh `audit_logs` tanpa indeks.

## Pendekatan
Ada tiga pilihan yang dipertimbangkan:
- **(A) Dipilih.** Kolom profil langsung di tabel peran (`students`, `lecturers`, `admins`). Log aktivitas dan peringatan dihitung saat dibaca dari `audit_logs`.
  - Tidak perlu tabel baru untuk peringatan.
  - Ambang (5×/15 menit) bisa diubah tanpa migrasi data.
- (B) Tabel `user_profiles` terpisah. Lebih rapi, tetapi menambah join di semua query profil yang sudah ada.
- (C) Tabel `security_alerts` yang diisi saat kejadian. Lebih cepat dibaca, tetapi menambah logika di jalur login yang sensitif dan butuh status "sudah ditangani". Bisa jadi pengembangan berikutnya.

## Desain

### Migrasi 15 (`15_profile_activity.sql`)
- Kolom yang ditambahkan:
  - `students`, `lecturers`, `admins`: `gender CHAR(1) NULL CHECK (gender IN ('L','P'))`, `bio VARCHAR(300)`, `email VARCHAR(120)`, `phone VARCHAR(20)`.
  - `lecturers` saja: `academic_title_prefix VARCHAR(30)` (mis. "Dr.") dan `academic_title_suffix VARCHAR(60)` (mis. "S.Kom., M.Kom.").
- Indeks untuk peringatan:
  - `idx_audit_action_time ON audit_logs(action, created_at DESC)`;
  - `idx_audit_ip_time ON audit_logs(ip_address, created_at DESC) WHERE action = 'LOGIN_FAILED'`.
- Email tidak dibuat unik, karena satu email keluarga bisa dipakai bersama.

### Validasi (zod)
- `email`: format email, maksimal 120 karakter, huruf kecil, boleh kosong (berarti null).
- `phone` (no. WA): dinormalisasi ke format `62…`. Input `08…`, `+62…`, atau `62…` diterima. Setelah normalisasi harus 10–15 digit.
- `bio`: maksimal 300 karakter, di-trim.
- `gender`: `L`/`P`/null.
- Gelar: maksimal 30/60 karakter, tanpa karakter kontrol.

### Endpoint
| Metode | Path | Siapa | Isi |
|---|---|---|---|
| GET | `/auth/me` | semua | ditambah `gender, bio, email, phone`, dan gelar untuk dosen |
| PATCH | `/auth/me/profile` | semua | hanya `bio, email, phone`. Kolom lain ditolak 400. Audit `PROFILE_UPDATED` (metadata: nama kolom yang berubah, tanpa nilainya) |
| PATCH | `/admin/students/:id`, `/admin/lecturers/:id` (yang sudah ada) | admin dalam cakupan | ditambah `gender, email, phone`, dan gelar untuk dosen. Audit admin seperti biasa |
| GET | `/users/:id/profile` | semua | profil publik: nama, gelar, jenis kelamin, bio, foto, prodi/peran. `email`/`phone` hanya ada bila peminta berhak (aturan hubungan). Bila tidak berhak, kedua kolom itu tidak dikirim (bukan 403). Pengguna tidak dikenal atau nonaktif → 404 |
| GET | `/auth/me/activity?cursor=&limit=20` | semua | log 90 hari, berhalaman dengan cursor `id`, daftar aksi diizinkan (allowlist) |
| GET | `/admin/security-alerts?days=7` | admin | daftar peringatan dalam cakupan, `days` 1–30 |

**Aturan hubungan untuk kontak** (fungsi `canSeeContact(viewer, target)`):
- peminta adalah target sendiri, atau admin yang cakupannya meliputi target;
- dosen ↔ mahasiswa bila dosen mengampu kelas aktif (periode aktif) yang diikuti mahasiswa itu, atau dosen adalah wali rombel mahasiswa itu;
- dosen ↔ dosen: tidak (kontak antar dosen di luar sistem);
- mahasiswa ↔ mahasiswa: tidak.

**Daftar aksi log aktivitas (allowlist):** `LOGIN_SUCCESS`, `LOGIN_FAILED`, `LOGOUT`, `PASSWORD_CHANGED`, `FACE_*`, `BIOMETRIC_*`, `PROFILE_PHOTO_*`, `PROFILE_UPDATED`, `SUBMISSION_*`, `ATTENDANCE_*` (milik sendiri), dan `GRADE_*` (untuk dosen).
- Server mengirim `{id, action, label, created_at, ip_address, summary}`. `summary` dibentuk di server dari metadata yang aman (mis. judul tugas, nama MK). Metadata mentah tidak pernah dikirim.
- Label Bahasa Indonesia dibuat di server (mis. "Login berhasil").

**Jenis peringatan** (dihitung dengan SQL dari `audit_logs` dalam rentang `days`):
- `LOGIN_BURST_ACCOUNT`: ≥ 5 `LOGIN_FAILED` untuk satu `user_id` dalam satu jendela 15 menit.
- `LOGIN_BURST_IP`: ≥ 5 `LOGIN_FAILED` dari satu IP dalam satu jendela 15 menit, lintas akun. Hanya untuk department admin.
- `INACTIVE_LOGIN`: `LOGIN_FAILED` dengan metadata alasan akun nonaktif. Bila jalur login belum mencatat alasan ini, ditambahkan `reason: 'inactive'` di metadata.
- `ATTENDANCE_LOCKOUT`: kejadian kunci kode presensi (aksi yang sudah ada untuk batas percobaan; bila belum ada, ditambah `ATTENDANCE_CODE_LOCKED`).
- Setiap peringatan berisi `{type, label, user (id, identifier, nama, prodi) | ip, count, first_at, last_at}`, diurutkan dari `last_at` terbaru.

### Aplikasi (Flutter)
- **Profil saya:**
  - Bagian "Tentang & kontak" menampilkan gelar, jenis kelamin, bio, email, dan WA.
  - Tombol "Ubah" membuka bottom sheet dengan isian bio, email, dan WA.
  - Gelar dan jenis kelamin hanya ditampilkan, dengan catatan "diubah oleh admin".
- **"Aktivitas akun":** layar daftar berhalaman ("Muat lagi"), ikon per jenis, dan teks "Bukan Anda? Segera ganti password" pada login dari IP yang tidak dikenali. Teks ini hanya informatif, tidak ada deteksi.
- **Profil orang lain:** layar `UserProfileScreen` dibuka dari:
  - nama dosen di detail kelas;
  - daftar mahasiswa kelas/perwalian di sisi dosen;
  - daftar pengguna di sisi admin.
  Bila kontak tersedia, ada tombol "Email" (`mailto:`) dan "WhatsApp" (`https://wa.me/62…`) lewat `url_launcher`. Dependensi baru ini perlu dikonfirmasi saat plan.
- **Admin:** form edit mahasiswa/dosen yang sudah ada mendapat isian jenis kelamin, email, WA, dan gelar untuk dosen. Menu baru "Peringatan keamanan" berisi daftar kartu per peringatan dan filter 1/7/30 hari.

### Keamanan
- PATCH profil sendiri memakai allowlist kolom.
- `canSeeContact` diuji per pasangan peran.
- `/users/:id/profile` tidak membocorkan keberadaan akun nonaktif (404 sama seperti akun yang tidak ada).
- Log aktivitas hanya untuk `user_id = req.user.id`, tidak ada parameter user.
- Peringatan menerapkan scope prodi lewat `loadAdminScope`/`programFilter`.
- Metadata audit `PROFILE_UPDATED` tidak menyimpan nilai email/WA.

### Data demo
- `demo.sql` bagian Fase 4B:
  - gelar dan jenis kelamin untuk semua dosen demo;
  - email dan WA untuk sebagian mahasiswa dan dosen;
  - beberapa `LOGIN_FAILED` beruntun pada satu akun mahasiswa dan satu IP, supaya halaman peringatan berisi.
- `restore.sh` diperbarui bila perlu.

## Pembagian kerja (perkiraan task)
1. Migrasi 15 + test migrasi.
2. Backend profil: `/auth/me`, PATCH `/auth/me/profile`, field admin, dan `GET /users/:id/profile` dengan `canSeeContact`.
3. Backend log aktivitas + peringatan keamanan (termasuk penanda `reason: 'inactive'`/lockout bila belum ada).
4. Flutter profil saya, edit profil, dan profil orang lain + tombol kontak.
5. Flutter aktivitas akun + admin (field form + layar peringatan).
6. Seed, dokumentasi, dan skenario uji.

## Batasan
- Setiap task berhenti untuk commit oleh pengguna (tanpa auto-commit).
- Migrasi/seed DB `sisdik` dijalankan pengguna setelah ditanya.
- Jangan `dart format` file lama.
- Backend diuji dengan `npm test`, Flutter dengan `flutter analyze && flutter test`.

## Keputusan yang saya ambil (silakan koreksi)
- Gelar dipecah menjadi depan dan belakang, karena format Indonesia "Dr. Nama, S.Kom., M.Kom.".
- WA disimpan dalam format `62…` agar tautan `wa.me` langsung jalan.
- Kontak yang tidak berhak dilihat tidak dikirim sama sekali (bukan disensor), dan tidak ada 403.
- Dosen ↔ dosen tidak saling melihat kontak.
- Peringatan dihitung saat dibaca tanpa status "ditangani". Bila nanti perlu ditandai selesai, itu pendekatan C.
- Retensi log aktivitas 90 hari hanya membatasi tampilan; `audit_logs` tidak dihapus.
- Menambah dependensi `url_launcher` untuk tombol Email/WhatsApp.
