# SISDIK — Progress

> **Cara memperbarui (wajib untuk developer dan AI agent):** setelah menyelesaikan tugas, (1) centang di file fase terkait, (2) perbarui tabel di bawah, (3) tambah satu baris di "Log Perubahan". Fase dianggap selesai hanya jika **semua Goals** di file fasenya terpenuhi.

**Fase aktif:** Phase 5 — Biometric Security
**Terakhir diperbarui:** 2026-12-01

## Status Fase
| # | Fase | Status | File |
|---|---|---|---|
| 1 | Foundation | ✅ Selesai | [phase-1](phases/phase-1-foundation.md) |
| 2 | Authentication & Security | ✅ Selesai | [phase-2](phases/phase-2-auth-security.md) |
| 3 | Student Module | ✅ Selesai | [phase-3](phases/phase-3-student-module.md) |
| 4 | Lecturer Module | 🟡 Berjalan | [phase-4](phases/phase-4-lecturer-module.md) |
| 5 | Biometric Security | 🟡 Berjalan | [phase-5](phases/phase-5-biometric.md) |
| 6 | Testing & Security Validation | ⬜ Belum | [phase-6](phases/phase-6-testing-validation.md) |

Legenda: ⬜ belum, 🟡 berjalan, ✅ selesai (semua goals terpenuhi).

## Checklist Fase
- [x] Phase 1 — Foundation
- [x] Phase 2 — Authentication & Security
- [x] Phase 3 — Student Module
- [x] Phase 4 — Lecturer Module
- [ ] Phase 5 — Biometric Security
- [ ] Phase 6 — Testing & Security Validation

## Ringkasan yang Sudah Dikerjakan
- PRD selesai ditulis dan dilengkapi `prd-addendum.md`.
- Struktur monorepo dibuat: `.github`, `.vscode`, `backend-api`, `docs`, `mobile_app`, `.gitignore`, `README.md`.
- Git diinisialisasi.
- Lingkungan Android di Ubuntu disiapkan (JDK 17, Android SDK via command-line tools, `flutter doctor`), `.vscode/launch.json` dibuat.
- Prototipe awal (tabel `users(name,email)`, endpoint `/api/users`, layar daftar user) pernah dibuat untuk uji koneksi. **Akan dibuang/diganti** di Phase 1–2.
- Hasil uji HP fisik: terdeteksi sebagai `sisdik-2301001`, terhubung ke database `sisdik`, dan berhasil menjalankan aplikasi demo.

## Yang Sedang Dikerjakan
- Phase 2: backend auth/session/password dan Flutter auth A1–A5 telah diimplementasikan serta diuji otomatis. Backend 14/14 test lulus dan Flutter analyze/2 widget test lulus. Akun 2405102086 berhasil diuji login dan ganti password; logout/expiry, lupa password end-to-end, dan role lintas endpoint belum terverifikasi penuh.
- Phase 3: API dan layar mahasiswa telah diimplementasikan; spesifikasi S1–S7 ditambahkan ke `docs/ui-screens.md`. Backend 26/26 test lulus; Flutter analyze tidak menemukan issue dan 2 widget test lulus. Verifikasi upload mencakup PDF/DOCX/ZIP valid, batas 10 MB, `.exe`, konten palsu, deadline, revisi versi, UUID, URL statis, dan proteksi NIM/IPK. Alur login, navigasi, upload, dan perubahan status sudah berhasil diuji pada HP fisik.
- Phase 4: endpoint dosen, kepemilikan MK/tugas, create/update/delete, daftar pengumpulan, unduh terautentikasi, audit, UI L1-L5, routing berbasis role, serta paket unduh/buka file telah diimplementasikan. Backend 34/34 test, Flutter analyze, dan 2 widget test lulus. Data dummy dosen tersedia di `backend-api/db/seeds/lecturer-test-data.csv`; alur lintas dosen-mahasiswa pada HP masih menjadi verifikasi terbuka.
- Phase 5: tabel biometric telah tersedia, endpoint enable/disable/login, revokasi pada ganti/reset password, audit, secure storage UUID/token, dukungan Face, fallback password, dan UI profil/login telah diimplementasikan. Backend 35/35 test, Flutter analyze, dan 2 widget test lulus; uji Face dan alur perangkat fisik masih terbuka.
- Phase 5B: Face Recognition berbasis kamera lokal, FastAPI/OpenCV LBPH, izin kamera, migrasi `face_credentials`, route enroll/verify/disable, dan layar kamera Flutter telah ditambahkan sebagai MVP; migrasi dan uji fisik masih terbuka.
- Perbaikan navigasi login Face kamera: setelah sesi berhasil dibuat, route `/face` mode login sekarang diarahkan ke Home; mode enroll tetap tidak dialihkan. Uji widget mencakup redirect login dan enroll.
- Enrolmen Face lokal kini memandu lima pose ringan (lurus, kiri, kanan, atas, bawah) dan melatih template multi-sampel; login cukup satu selfie. Backend memberi respons `503 FACE_SERVICE_UNAVAILABLE` jika layanan Face mati. Foto sementara dihapus setelah dibaca; uji perangkat fisik tetap terbuka.
- Tindak lanjut uji HP: preview kamera dipusatkan agar rasio tidak tertarik dan threshold LBPH demo disetel 90 untuk toleransi variasi cahaya. Deteksi memakai beberapa cascade. Enrolmen berhasil, tetapi login aktual masih perlu diuji ulang pada HP.
- Analisis laporan semua wajah dapat login: threshold 90 terlalu longgar dan seluruh pose sebelumnya dilatih dengan satu label sehingga LBPH menggabungkan pose menjadi satu kelas yang luas. Matcher kini memakai label terpisah per pose dan threshold konservatif 30; satu uji sintetis menerima sampel enroll dan menolak input berbeda. Wajib verifikasi negatif pada HP sebelum demo keamanan.
- Analisis laporan kembali ke login setelah Face: log Face service mencatat `/verify` 200, sehingga permintaan tidak ditolak oleh service; handler kamera kemudian memanggil `Navigator.pop()` setelah provider mengubah status auth, yang berisiko memunculkan kembali route login di stack GoRouter. Handler sukses kini memakai `context.go('/home')` untuk mengganti stack.
- Akar penyebab lanjutan kembali ke login: interceptor Dio memperlakukan setiap HTTP 401 sebagai sesi kedaluwarsa. Penolakan wajah dari endpoint publik `/auth/face/verify` lalu membuka dialog sesi berakhir dan mengarahkan ke login. Endpoint login publik kini dikecualikan dari handler sesi; 401 protected API tetap mencabut sesi seperti semula.
- Penjelasan wajah terdaftar tetapi tidak dikenali: `/verify` 200 dari FastAPI hanya berarti request diproses; hasil cocok/tidak cocok ada pada `verified`. Matcher saat ini memakai ambang LBPH 30, sehingga foto login yang sama orangnya tetapi berbeda pencahayaan, jarak, atau crop dapat ditolak. Service kini mencatat hanya `verified/distance/threshold` lokal (tanpa foto, identifier, atau template) untuk kalibrasi percobaan berikutnya.

## Log Perubahan
| Tanggal | Perubahan |
|---|---|
| 2026-11-25 | Dokumen konteks, addendum, rancangan DB, kontrak API, dan file fase dibuat. |
| 2026-11-25 | Bagian "Migrasi" ditambahkan ke database-design.md; `docs/ui-screens.md` dibuat dan dirujuk dari fase 1–5. |
| 2026-11-25 | Fondasi backend/mobile Phase 1 ditambah: environment validation, health API, middleware, 4 migrasi, scripts create/import user, theme/font, Dio, widget bersama, dan README setup. Pengujian backend/mobile otomatis lulus; setup database dan uji HP fisik belum dilakukan. |
| 2026-11-25 | Hasil verifikasi database dan pengujian yang sudah terbukti. Uji HP fisik masih tertunda. |
| 2026-11-25 | Verifikasi Phase 1: database `sisdik` dan `sisdik_test` tersedia, 4 migrasi tercatat, akun demo `2301001` memakai hash `$argon2id$`, kursus demo tersedia, health endpoint mengembalikan status `ok/db up`, test backend 2/2 lulus, Flutter analyze dan test lulus. Belum ada perangkat Android terdeteksi oleh `adb`. |
| 2026-11-25 | Status akhir Phase 1 diperbarui setelah semua goal terverifikasi termasuk HP fisik. |
| 2026-11-25 | Verifikasi akhir: database `sisdik` dan `sisdik_test` tersedia dengan 4 migrasi, akun demo Argon2id tersedia, health endpoint berstatus `ok/db up`, test backend 2/2 dan Flutter analyze/test lulus. Aplikasi berhasil dipasang dan dijalankan pada Infinix X6858 melalui `adb reverse`; layar menampilkan `Status: ok · DB: up`. Phase 1 dinyatakan selesai. |
| 2026-11-25 | Implementasi Phase 2 ditambah: password Argon2id/policy, JWT 30 menit/session revocation, middleware authenticate/role/password, endpoint login/logout/change-password/forgot-password/me/history, reset-password CLI, audit auth, serta AuthProvider/router/layar Auth Flutter. Backend 10 test lulus dan Flutter analyze/widget test lulus. Uji end-to-end HP masih terbuka. |
| 2026-11-25 | Placeholder bottom navigation 3 tab (Home/Courses/Profile) ditambahkan beserta tombol logout sementara; widget test login dan shell kedua-duanya lulus. |
| 2026-11-25 | Verifikasi lanjutan Phase 2: backend 14 test lulus, Flutter analyze dan 2 widget test lulus, A1 Splash serta state hide/show/rule A4 diperbaiki, dan riwayat password membedakan `forced_change`/`self_change`. Akun 2405102086 berhasil login lalu ganti password dan `must_change_password=false`; uji lupa/reset, logout/expiry HP, dan role lintas endpoint tetap terbuka. |
| 2026-11-25 | Phase 2 dinyatakan selesai setelah pengujian login, lupa/reset password, ganti password, logout, sessi kedaluwarsa, role lintas endpoint, dan layar A1–A5 pada backend/mobile berhasil. |
| 2026-11-26 | Implementasi backend Phase 3 ditambahkan: endpoint mahasiswa Home/Courses/Detail Tugas/upload/riwayat, filter kepemilikan, validasi PDF/DOCX/ZIP, batas 10 MB, UUID, SHA-256, transaksi versi terbaru, dan audit akses ditolak. Backend 19/19 test lulus. Mobile belum dilanjutkan karena rancangan `docs/ui-screens.md` saat ini tidak memuat S1–S7 Mahasiswa. |
| 2026-11-26 | Implementasi Mobile Phase 3 ditambahkan: S1–S7 dirumuskan, layanan API mahasiswa, Home/Courses/Detail MK/Detail Tugas/Profile, pemilihan file, konfirmasi, progres upload, serta state loading/error/empty. Flutter analyze lulus dan 2 widget test lulus; uji alur end-to-end di HP masih terbuka. |
| 2026-11-29 | Verifikasi regresi Phase 3 ditutup untuk aturan upload: backend 26/26 test lulus, Flutter analyze dan 2 widget test lulus, format PDF/DOCX/ZIP, batas ukuran, magic bytes, revisi/deadline, UUID, URL statis, dan proteksi NIM/IPK terbukti. Hanya alur end-to-end HP yang tetap terbuka. |
| 2026-11-29 | Phase 3 ditutup setelah seluruh goal terpenuhi, termasuk alur lengkap login → Home → mata kuliah → tugas → upload → status Sudah dikumpulkan pada HP fisik. Koneksi Android HTTP lokal diperbaiki melalui izin cleartext; backend 26/26 test, Flutter analyze, dan 2 widget test lulus. |
| 2026-11-29 | Phase 4 backend/UI awal ditambahkan: endpoint dosen, audit tugas/file, layar L1-L5, routing berdasarkan role, dan data dummy dosen di `backend-api/db/seeds/lecturer-test-data.csv`. Backend 34/34 test, Flutter analyze, dan 2 widget test lulus. Pengujian HP lintas mahasiswa-dosen masih perlu dilakukan sebelum Phase 4 ditutup. |
| 2026-11-29 | Implementasi Phase 4: endpoint dosen, kepemilikan MK/tugas, create/update/delete, daftar pengumpulan, unduh terautentikasi, audit, UI L1-L5, routing berbasis role, serta paket unduh/buka file telah diimplementasikan. Backend 34/34 test, Flutter analyze, dan 2 widget test lulus. Data dummy dosen tersedia di `backend-api/db/seeds/lecturer-test-data.csv`; alur lintas dosen-mahasiswa pada HP masih menjadi verifikasi terbuka. |
| 2026-11-29 | Script `npm run seed` diperbaiki dari nilai tidak valid menjadi `node scripts/seed.js`; script membaca `db/seeds/demo.sql` dan telah lolos pemeriksaan sintaks serta tercatat pada npm scripts. Eksekusi seed tetap dilakukan saat testing sesuai instruksi database. |
| 2026-11-29 | Seed demo diperbaiki: seluruh jam jadwal memakai format PostgreSQL `HH:MM` mengganti `HH.MM`, sehingga tidak lagi gagal pada konversi ke tipe `TIME`. |
| 2026-11-29 | Diagnostik koneksi HP: backend Express dinyalakan ulang pada port 3000, `/api/v1/health` mengembalikan status `ok/db up`, `adb reverse tcp:3000 tcp:3000` aktif, dan aplikasi Flutter dipasang ulang dengan `API_URL=http://localhost:3000/api/v1`. |
| 2026-11-29 | Verifikasi lintas role Phase 4 ditambahkan: backend 35/35 test lulus, termasuk tugas dosen yang muncul pada Home mahasiswa MK terkait. Flutter analyze dan 2 widget test lulus. Akun dosen dummy `19800202` ditambahkan ke seed relasi MK. Hanya alur HP lintas dosen-mahasiswa yang belum dilakukan manual. |
| 2026-11-30 | Implementasi Phase 5: tabel biometric telah tersedia, endpoint enable/disable/login, revokasi pada ganti/reset password, audit, secure storage UUID/token, dukungan Face, fallback password, dan UI profil/login telah diimplementasikan. Backend 35/35 test, Flutter analyze, dan 2 widget test lulus; uji Face dan alur perangkat fisik masih terbuka. |
| 2026-11-30 | Phase 5 biometric diimplementasikan: endpoint enable/disable/login, SHA-256 token acak 32 byte, revokasi pada ganti/reset password, audit, UUID/deviceId, secure storage, local_auth Face, fallback password, serta toggle profile/login mobile. Backend 35/35 test, Flutter analyze, dan 2 widget test lulus. Uji Face, dua akun, dan logout di HP fisik masih terbuka. |
| 2026-11-30 | Pengujian `npm test` backend lulus 35/35 test. |
| 2026-11-30 | Pengujian `flutter analyze && flutter test` lulus dengan Flutter analyze bersih dan 2 widget test. |
| 2026-11-30 | Verifikasi otomatis terbaru lulus: backend `35/35` test dan Flutter `flutter analyze` bersih dengan `2/2` widget test. |
| 2026-11-30 | Pengujian HP Infinix X6858 Android 15/API 35: `getAvailableBiometrics` tidak memuat `face`; Face-only diikuti, opsi disembunyikan, dan login password tetap tersedia. |
| 2026-11-30 | Phase 5B Face Lokal ditambahkan: FastAPI/OpenCV LBPH, virtual environment, migrasi `face_credentials`, route Express enroll/verify/disable, izin kamera, dan layar selfie Flutter; migrasi database serta uji di HP belum dijalankan. |
| 2026-11-30 | Phase 5B validasi otomatis: layanan FastAPI `/health` mengembalikan `ok/model opencv-lbph-v1`; backend 35/35 test lulus; Flutter analyze bersih dan 2 widget test lulus. |
| 2026-12-01 | Memperbaiki navigasi login Face kamera lokal: pengguna yang sudah terautentikasi diarahkan ke Home, sementara mode enroll tidak berubah. Flutter analyze bersih dan 3/3 widget test lulus; uji kamera/Faces fisik tetap terbuka. |
| 2026-12-01 | Menambahkan enrolmen Face dengan arahan lima pose dan training LBPH multi-sampel; API meneruskan lima foto sementara dan menyimpan template, login mencocokkan satu selfie. Backend 35/35 test, Flutter analyze dan 3/3 widget test lulus; uji training/verify service sintetis lulus. Uji kamera dan kualitas pencocokan pada HP masih terbuka. |
| 2026-12-01 | Menangani laporan login Face gagal dan preview memanjang: preview kini mempertahankan rasio, threshold LBPH demo disetel 90, dan deteksi mendukung beberapa cascade/pose ringan. Flutter analyze/test dan backend 35/35 lulus; login fisik masih perlu dicoba ulang untuk memeriksa request `/verify`. |
| 2026-12-01 | Memperbaiki potensi false-accept LBPH: threshold 90 diturunkan ke 30, tiap pose menjadi kelas terpisah, dan preprocessing wajah dinormalisasi. Uji sintetis genuine/impostor lulus; backend 35/35 dan Flutter 3/3 lulus. Uji wajah orang berbeda pada HP masih wajib sebelum demo. |
| 2026-12-01 | Memperbaiki kembali ke login setelah Face login: log service menunjukkan `/verify` merespons 200; navigasi sukses kamera diganti dari pop ke `context.go('/home')`. Flutter analyze bersih dan 3/3 widget test lulus; hot restart telah diterapkan pada HP, uji login fisik setelah perbaikan menunggu pengguna. |
| 2026-12-01 | Memperbaiki interceptor yang menganggap 401 Face mismatch sebagai sesi kedaluwarsa; login publik kini tetap di layar verifikasi dan menampilkan pesan wajah tidak cocok, sementara 401 `/me` tetap expire session. Flutter analyze bersih dan 4/4 widget test lulus. |