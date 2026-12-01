# Phase 5 — Biometric Security

**Tujuan:** pengguna dapat login dengan Face Recognition bawaan perangkat sebagai alternatif password.
**Prasyarat:** Phase 2 ✅ (Phase 3–4 sebaiknya selesai). Rujukan: addendum D-07 dan D-08.

## Tugas
### Backend
- [x] Migrasi/verifikasi tabel `biometric_credentials`.
- [x] `POST /auth/biometric/enable`: token acak 32 byte (`crypto.randomBytes`), simpan hash SHA-256, kedaluwarsa 30 hari, tolak duplikat aktif per (user, device) dengan mencabut yang lama.
- [x] `DELETE /auth/biometric`: cabut kredensial perangkat.
- [x] `POST /auth/biometric/login`: verifikasi hash dengan perbandingan waktu konstan, cek kedaluwarsa/dicabut/akun aktif, buat sesi dan JWT baru; pesan error generik.
- [x] Ganti/reset password mencabut semua kredensial biometric user, termasuk data wajah `face_credentials` (ganti password via aplikasi ditambahkan 2026-12-01; script reset sudah lebih dulu).
- [x] Audit: `BIOMETRIC_ENABLED/DISABLED/LOGIN`.

### Mobile
- [x] Tinjau bagian Biometric (B1–B2) di `docs/ui-screens.md` **sebelum** menulis kode.
- [x] Konfigurasi platform: `USE_BIOMETRIC` di `AndroidManifest`, `MainActivity` memakai `FlutterFragmentActivity`.
- [x] `BiometricService`: cek `isDeviceSupported`, `getAvailableBiometrics` (hanya `face` yang dianggap didukung), autentikasi via `local_auth`.
- [x] Profile: toggle aktifkan/nonaktifkan; tampil hanya bila Face didukung, lengkap dengan penjelasan bila tidak didukung.
- [x] Penyimpanan token biometric di secure storage dengan kunci `bio_token:<identifier>`; `deviceId` acak (UUID) dibuat sekali dan disimpan.
- [x] Layar login: tombol "Masuk dengan wajah" muncul bila ada token tersimpan untuk akun terakhir yang login; prompt biometric dulu, baru panggil API.
- [x] Fallback ke password jika gagal/dibatalkan/tidak didukung.
- [x] Logout tidak menghapus token biometric; nonaktifkan menghapusnya (di server dan secure storage).
- [x] Login Face kamera lokal mengalihkan pengguna terautentikasi ke Home; mode pendaftaran tetap kembali ke profil.
- [x] Enrolmen Face lokal memberi arahan lima pose ringan dan melatih template dari lima sampel; login mencocokkan satu selfie terhadap seluruh sampel.
- [x] Matcher Face lokal diganti dari LBPH ke OpenCV YuNet + SFace (pelurusan wajah, cosine similarity ≥ 0,363, cek konsistensi lima sampel enrolmen); template lama wajib didaftarkan ulang.
- [x] Uji HP: pemilik wajah berhasil login dan wajah orang lain ditolak dengan model YuNet + SFace (dilaporkan pengguna 2026-12-01).
- [x] Liveness sederhana sesuai D-22: tantangan toleh kiri/kanan acak dari server (sekali pakai, 60 detik), dua foto (lurus + menoleh) harus cocok dengan template dan arah yaw landmark YuNet harus sesuai; arah kiri dikalibrasi dari sampel enrolmen kiri/kanan.
- [x] Profil: status data wajah (`faceEnrolled` dari `GET /me`), daftar/daftar ulang, dan `Hapus Data Wajah` dengan konfirmasi (memanggil `DELETE /auth/face`).
- [x] Fitur Face kamera disembunyikan saat face service offline (B3 butir 1 dan 7): endpoint `GET /auth/face/status`, tombol daftar di Profil dan tombol login wajah hanya tampil bila online. Uji HP lulus 2026-12-02 (FastAPI dimatikan → tombol hilang; dinyalakan → muncul lagi).
- [x] Perbaikan router: pengguna login dapat membuka `/change-password` dari Profil (sebelumnya dialihkan ke Home).
- [x] Uji HP liveness: toleh sesuai arah lolos, arah salah/tidak menoleh/foto di layar HP lain ditolak; wajah teman ditolak. Ambang similarity dinaikkan ke 0,50 (hasil di `docs/security-design.md`).

## Goals
- [x] Di HP demo, `getAvailableBiometrics` terdeteksi memuat `face` (catat hasil uji dan tipe HP di `docs/security-design.md`). Jika tidak, buat keputusan bersama (lihat Q-02). — Infinix X6858 tidak memuat `face`; keputusan: Face kamera lokal (D-22).
- [x] Aktifkan biometric → logout → login dengan wajah berhasil dan menghasilkan sesi baru. — Dibuktikan lewat Face kamera di HP (2026-12-01).
- [x] Wajah gagal/dibatalkan → tetap bisa login dengan password. (Uji HP 2026-12-01: setelah wajah teman ditolak, login password berhasil.)
- [x] Setelah dinonaktifkan, login biometric ditolak walau token lama dikirim langsung ke API. — Test otomatis Face lulus (`tests/face-revocation.test.js`); uji HP 2026-12-02: `Hapus Data Wajah` di Profil → login wajah ditolak.
- [x] Setelah ganti password, token biometric lama ditolak. — Data wajah ikut dicabut; test otomatis lulus dan uji HP 2026-12-02 lulus (login wajah ditolak setelah ganti password).
- [x] Dua akun di satu HP memiliki pengaturan biometric masing-masing. — Uji HP 2026-12-02 dengan akun kedua `2405102085`: status wajah per akun terpisah, wajah pemilik tidak bisa masuk ke akun tanpa data wajah.
- [x] HP tanpa Face Recognition tidak menampilkan opsi biometric dan login password tetap normal. — Infinix X6858 (lihat `docs/security-design.md`).
- [x] UI biometric sesuai `docs/ui-screens.md` (B1–B2), termasuk pesan saat tidak didukung atau token tidak berlaku. — Dicek pengguna di HP 2026-12-02, termasuk B3.
- [x] Database tidak menyimpan foto mentah; hanya hash token (Face bawaan) dan vektor ciri wajah (Face kamera, D-22). (Bunyi diubah 2026-12-01 atas persetujuan pengguna karena Face kamera wajib menyimpan template.) — Kode terverifikasi tidak menyimpan foto; 15 baris template LBPH lama (crop wajah 200×200) dihapus pengguna 2026-12-02, tabel kini hanya berisi `opencv-yunet-sface-v3`.

## Di luar scope
Fingerprint dan liveness detection tingkat produksi (liveness Phase 5B hanya tantangan toleh sederhana sesuai D-22; video replay masih dapat lolos). Face kamera lokal MVP (Phase 5B) mengikuti spesifikasi B3 di `docs/ui-screens.md`; ini bukan Face Unlock bawaan Android dan bukan verifikasi biometrik kuat.