# SISDIK — Progress

> **Cara memperbarui (wajib untuk developer dan AI agent):** setelah menyelesaikan tugas, (1) centang di file fase terkait, (2) perbarui tabel di bawah, (3) tambah satu baris di "Log Perubahan". Fase dianggap selesai hanya jika **semua Goals** di file fasenya terpenuhi.

**Fase aktif:** — (semua fase selesai; MVP siap demo)
**Terakhir diperbarui:** 2026-12-02

## Status Fase
| # | Fase | Status | File |
|---|---|---|---|
| 1 | Foundation | ✅ Selesai | [phase-1](phases/phase-1-foundation.md) |
| 2 | Authentication & Security | ✅ Selesai | [phase-2](phases/phase-2-auth-security.md) |
| 3 | Student Module | ✅ Selesai | [phase-3](phases/phase-3-student-module.md) |
| 4 | Lecturer Module | ✅ Selesai | [phase-4](phases/phase-4-lecturer-module.md) |
| 5 | Biometric Security | ✅ Selesai | [phase-5](phases/phase-5-biometric.md) |
| 6 | Testing & Security Validation | ✅ Selesai | [phase-6](phases/phase-6-testing-validation.md) |

Legenda: ⬜ belum, 🟡 berjalan, ✅ selesai (semua goals terpenuhi).

## Checklist Fase
- [x] Phase 1 — Foundation
- [x] Phase 2 — Authentication & Security
- [x] Phase 3 — Student Module
- [x] Phase 4 — Lecturer Module
- [x] Phase 5 — Biometric Security
- [x] Phase 6 — Testing & Security Validation

## Ringkasan yang Sudah Dikerjakan
- PRD selesai ditulis dan dilengkapi `prd-addendum.md`.
- Struktur monorepo dibuat: `.github`, `.vscode`, `backend-api`, `docs`, `mobile_app`, `.gitignore`, `README.md`.
- Git diinisialisasi.
- Lingkungan Android di Ubuntu disiapkan (JDK 17, Android SDK via command-line tools, `flutter doctor`), `.vscode/launch.json` dibuat.
- Prototipe awal (tabel `users(name,email)`, endpoint `/api/users`, layar daftar user) pernah dibuat untuk uji koneksi; sisa kodenya dihapus pada pembersihan Phase 6 (2026-12-02).
- Hasil uji HP fisik: terdeteksi sebagai `sisdik-2301001`, terhubung ke database `sisdik`, dan berhasil menjalankan aplikasi demo.

## Yang Sedang Dikerjakan
- Phase 1–3: ditandai selesai. Phase 3 API/UI/upload diuji otomatis dan alur mahasiswa sampai upload berhasil diverifikasi di HP.
- **Phase 4 selesai (2026-12-02):** API/UI dosen, kontrol kepemilikan, unduh file, dan routing role; alur lengkap dosen–mahasiswa lulus di HP. Seed `demo.sql` mengaitkan dosen `19800202` ke ketiga MK. `npm run test:db` menguji SQL dosen ke `sisdik_test`.
- Phase 5 native biometric: backend, secure storage, pengaturan akun, dan alur local_auth sudah dibuat. Infinix X6858 Android 15 tidak melaporkan Face melalui `getAvailableBiometrics`; jalur native Face tidak tersedia di perangkat tersebut. Pengujian penolakan/expiry/token lintas akun masih perlu dipastikan sesuai daftar Goals.
- **Phase 5 selesai (2026-12-02):** semua Goals terpenuhi. Face kamera lokal memakai OpenCV YuNet + SFace (ambang 0,50) dengan liveness tantangan toleh kiri/kanan; Profil dapat mendaftar ulang/menghapus data wajah; fitur wajah disembunyikan saat face service offline; ganti password mencabut data wajah. Uji HP: pemilik lolos, wajah teman/arah salah/tidak menoleh/foto layar ditolak, dua akun terpisah. Template LBPH lama sudah dihapus dari database.
- Perbaikan yang sudah terpasang: preview kamera dipusatkan, navigasi sukses Face mengganti route ke Home, dan 401 dari endpoint login publik tidak dianggap sesi protected yang kedaluwarsa.
- **Phase 6 selesai (2026-12-02):** semua Goals terpenuhi. Backend 86 test (dari `sisdik_test` kosong), Flutter 20 test, uji restore identik, backup cron Minggu 20:00, PostgreSQL mati teruji di HP, repo bersih, dan skenario demo README berjalan penuh di HP tanpa error.
- Riwayat bug face recognition masa LBPH: [bug.md](bug.md) dan [agent-handoff.md](agent-handoff.md) (sudah terselesaikan).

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
| 2026-12-01 | Status Phase 5 diperjelas: enrollment lokal teruji berhasil, namun keberhasilan login Face pemilik dan penolakan impostor di HP belum terverifikasi. Ditambahkan rujukan bug dan handoff untuk agen berikutnya. |
| 2026-12-01 | Face lokal: LBPH diganti OpenCV YuNet + SFace (model ONNX di `face-service/models/` via `download_models.sh`), log similarity diperbaiki, template lama wajib daftar ulang. 7/7 unit test face-service lulus; uji sanity foto publik: orang sama 0,83–0,97, orang beda 0,14 (ambang 0,363). Uji HP belum. |
| 2026-12-01 | Liveness Face: endpoint `POST /auth/face/challenge` (arah kiri/kanan acak, sekali pakai, 60 detik), verify menerima foto lurus + menoleh, FastAPI memeriksa identitas kedua foto dan arah yaw (kalibrasi dari sampel enrolmen kiri/kanan), Flutter login dua langkah. Face-service 13/13, backend 41/41, Flutter analyze bersih dan 5/5 test lulus. Uji HP liveness belum. |
| 2026-12-01 | Uji HP Face + liveness lulus (pemilik 0,876–0,959; teman 0,318 ditolak; arah salah/tidak menoleh/foto layar ditolak). Ambang SFace dinaikkan ke 0,50 untuk margin impostor. |
| 2026-12-01 | Goals Phase 5: ganti password kini mencabut data wajah; router tidak lagi mengalihkan `/change-password` ke Home bagi pengguna login (bug sejak Phase 2). Backend 44/44, Flutter analyze bersih dan 6/6 test lulus. Goals 1, 2, 3, 7 tercentang; 4, 5, 6, 8 menunggu uji HP; 9 menunggu penghapusan template LBPH lama. |
| 2026-12-01 | Profil: status data wajah + `Hapus Data Wajah` (konfirmasi) untuk Goal 4; `GET /me` mengembalikan `faceEnrolled`. Backend 45/45, Flutter analyze bersih dan 8/8 test lulus. |
| 2026-12-01 | B3 butir 1 & 7: `GET /auth/face/status` (cek FastAPI `/health`, timeout 2 detik); tombol daftar wajah di Profil dan tombol login wajah hanya tampil bila face service online, hapus data wajah tetap tersedia. Backend 47/47, Flutter analyze bersih dan 9/9 test lulus. |
| 2026-12-02 | Goal 9 Phase 5: 15 template LBPH lama dihapus dari `face_credentials` oleh pengguna; tersisa hanya template `opencv-yunet-sface-v3`. |
| 2026-12-02 | Phase 5 ✅: Goals 4, 5, 6, 8 lulus uji HP (hapus wajah, ganti password, dua akun dengan akun `2405102085`, UI B1–B3). Dokumentasi contoh `create-user`/`reset-password` diperbaiki ke format argumen dipisah spasi. |
| 2026-12-02 | Analisis Phase 4: satu Goal tersisa (alur HP dosen–mahasiswa). Seed `demo.sql` diperbarui: dosen `19800202` mengampu MK, mahasiswa `2405102085` menggantikan `2301002` (akun tidak ada). Checklist Phase 4 dikembalikan ke belum selesai agar konsisten dengan tabel status. |
| 2026-12-02 | Model ONNX YuNet + SFace kini sengaja di-commit di `face-service/models/` (terlanjur masuk `main` lewat merge phase-4); `__pycache__`/`*.pyc` dikeluarkan dari tracking. |
| 2026-12-02 | Bug Phase 4: daftar pengumpulan, ubah, dan hapus tugas dosen selalu 500 karena `ownedAssignment` memakai `c.code` tanpa `JOIN courses c` (sejak 0caa696; test mock tidak menjalankan SQL). Diperbaiki; `errorHandler` kini mencatat error 500 di terminal; `npm run test:db` menjalankan SQL dosen ke `sisdik_test` dalam transaksi yang di-rollback (6/6 lulus, 5 gagal tanpa perbaikan). `npm test` 47 lulus, 6 dilewati. |
| 2026-12-02 | Flutter: `ApiClient.mapError` menampilkan pesan 4xx dari server (mis. hapus tugas 409, upload tipe/ukuran/deadline, deadline form dosen); 5xx tetap generik. Layar Pengumpulan, Home dosen, dan Detail MK memuat ulang setelah kembali dari ubah/hapus tugas. Flutter analyze bersih, 10/10 test lulus. |
| 2026-12-02 | Phase 4 ✅: alur HP dosen–mahasiswa lulus (buat tugas, upload, lihat/buka file, ubah tugas, tolak hapus 409). Semua Goals Phase 1–5 terpenuhi; fase aktif berikutnya Phase 6. |
| 2026-12-02 | Phase 6 dimulai: `npm test` kini menjalankan migrasi otomatis ke `sisdik_test` (pengaman nama `_test`) dan test DB dalam transaksi yang di-rollback; 23 test matriks keamanan via HTTP + PostgreSQL ditambahkan. Total 76/76 lulus; `sisdik_test` kosong setelah test. |
| 2026-12-02 | Nama event audit auth disamakan dengan D-17 (`LOGIN_SUCCESS`, `LOGIN_FAILED`, `LOGOUT`, `PASSWORD_CHANGED`, `PASSWORD_RESET`, plus `PASSWORD_RESET_REQUESTED`); event tambahan dan nama lama dicatat di D-17. 76/76 test lulus. |
| 2026-12-02 | Backup/restore D-18: `backup.sh` membaca `.env` dan default ke `/mnt/data/Polmed/mobiledev/database_backup`; `restore.sh` diperbaiki (tabel `assignment_submissions`, `face_credentials`), dijaga hanya ke `*_restore_test`, dan membandingkan jumlah baris dengan sumber. Uji restore menunggu dijalankan pengguna. |
| 2026-12-02 | Uji backup & restore lulus: dump 2026-12-02 01:14 di-restore ke `sisdik_restore_test`, 9 tabel utama identik dengan sumber; jadwal cron Minggu 20:00. |
| 2026-12-02 | Pembersihan Phase 6: kode mati prototipe/placeholder (9 file), file nyasar, dan `.screenshots/` dihapus; riwayat git diperiksa bersih dari rahasia. Backend 76/76, Flutter analyze bersih dan 10/10 lulus. |
| 2026-12-02 | Phase 6 langkah 4: validator/formatter Flutter dipindah ke `lib/core` dan diuji (20 test Flutter). Bug: nama file upload non-ASCII rusak (multer latin1) dan unduhan nama non-Latin1 500 → diperbaiki dengan `utils/filename.js` + header RFC 6266; jadwal tampil nama hari; aturan password NIM/NIP di UI. Backend 81/81. |
| 2026-12-02 | Deadline di 5 tampilan yang sebelumnya ISO mentah/UTC kini waktu lokal `8/12/2026 16:59`. Flutter analyze bersih, 20/20 test. |
| 2026-12-02 | Label aturan password menjadi `Tidak boleh sama dengan …`; waktu kirim pengumpulan dan riwayat ganti password kini waktu lokal `8/12/2026 16:59`. Flutter analyze bersih, 20/20 test. |
| 2026-12-02 | Phase 6 langkah 5: `security-design.md` (pemetaan prinsip → mekanisme → bukti uji, keterbatasan termasuk selisih D-20), `api-documentation.md` (semua ✅, contoh request/response, koreksi `gpa` pada login), skenario demo di README. Cron backup dikonfirmasi terpasang. |
| 2026-12-02 | D-20 diselaraskan: CORS tertutup (`cors({ origin: false })`), body JSON/form maks 100 KB (413 `PAYLOAD_TOO_LARGE`, JSON rusak 400). `npm test` 85/85 lulus dari `sisdik_test` kosong. Ditemukan: Express crash saat PostgreSQL mati (pool `pg` tanpa handler `error`). |
| 2026-12-02 | Availability: Express tidak lagi crash saat PostgreSQL mati (`pool.on('error')` di `config/db.js`); test `pool-resilience.db.test.js` memutus semua koneksi pool dan membuktikan proses hidup serta `/health` pulih (gagal tanpa perbaikan). Backend 86/86. |
| 2026-12-02 | Uji HP PostgreSQL dimatikan lulus: aplikasi menampilkan error state, `/health` 503 generik, pulih otomatis tanpa restart Express. Goal matriks Phase 6 tercentang; tersisa demo penuh di HP. |
| 2026-12-02 | Phase 6 ✅: demo penuh di HP lancar. Semua fase (1–6) selesai; MVP siap demo. |
| 2026-12-02 | Redesign Academic Blue (spec & plan di `docs/superpowers/`): token theme + komponen bersama, ilustrasi login beranimasi, semua layar mahasiswa/dosen/auth/Face dirombak; migrasi 6 (foto profil + CHECK prodi), endpoint `/me/photo` (sharp 512×512, tanpa EXIF/GPS, hanya pemilik), `studyProgram` + script `set-program`. Backend 117/117, Flutter analyze bersih 45/45. Migrasi ke `sisdik`, isi prodi, dan uji HP menunggu pengguna. |
| 2026-12-02 | Dashboard memuat ulang profil (`GET /me` → `AuthProvider.applyProfile`) saat dibuka/refresh, sehingga IPK/prodi baru tampil tanpa login ulang (sebelumnya hanya data login). Flutter analyze bersih, 48/48 test. |
| 2026-12-02 | Role admin/staf akademik (spec & plan `2026-12-02-admin-role*`): migrasi 7 (`admin`, `admins`, `study_programs`, FK prodi mahasiswa & MK), modul `/admin/*` (akun mahasiswa/dosen dengan password awal = NIM/NIP, nonaktif/aktif, reset, prodi, MK, dosen pengampu, MK per semester, permintaan reset, audit `ADMIN_*`), CLI `create-user --role admin`, `set-program` dihapus; Flutter shell admin `Home · Kelola · Profil` + 13 layar. Backend 167/167, Flutter analyze bersih 74/74. Migrasi 7 ke `sisdik`, admin pertama, dan uji HP menunggu pengguna. |
| 2026-12-02 | **Design System v2** (`docs/DESIGN_SYSTEM.md`, audit `docs/UI_AUDIT.md`) menggantikan Academic Blue: palet paper/ink/navy/amber (kontras status lama warning 2.15:1 dan success 3.30:1 diperbaiki), font Crimson Pro + Atkinson Hyperlegible Next/Mono (Manrope & IBM Plex Sans dihapus), komponen baru `ListGroup`/`ListRow`, `KeyValue`, `AssignmentRow`, dan seluruh layar mahasiswa/dosen/auth/admin dirombak tanpa mengubah state, aksi tombol, atau pemanggilan API. Badge 11px "Umum/Prodi lain" dan akun nonaktif yang dipudarkan dihapus; animasi menghormati *reduce motion*. `flutter analyze` bersih, Flutter 80 test lulus (3 test disesuaikan untuk token baru dan ukuran layar, 6 test komponen baru). Uji di HP fisik belum dilakukan. |
| 2026-12-13 | **Fase 1A struktur & admin** (spec `2026-12-13-fase-1-struktur-akademik-design`, plan `2026-12-13-fase-1a-struktur-admin`): migrasi 8 (jurusan KI, 4 prodi + jenjang, periode akademik aktif, rombel + dosen wali, status/angkatan mahasiswa, cakupan admin jurusan/prodi, jabatan dosen Kajur/Sekjur/Kaprodi/Kalab); semester dihitung otomatis; admin prodi dibatasi ke prodinya (404 + `ACCESS_DENIED`, aksi jurusan 403); input IPK admin dihapus; import mahasiswa CSV (pratinjau, semua-atau-tidak); seed demo baru 17 akun. Flutter: layar Periode, Rombel, Admin Prodi, Jabatan Dosen, Import CSV, form mahasiswa tanpa IPK. DB `sisdik` dikosongkan dan di-seed ulang (tanpa backup, atas keputusan pengguna). Backend 233/233, Flutter analyze bersih 86/86. Uji HP menunggu pengguna. |
| 2026-12-13 | Admin jurusan: baris chip prodi (`Semua prodi · MI · TK · TRPL · TMG`, dari database) di daftar Mahasiswa dan Mata Kuliah (menggantikan dropdown prodi MK); `GET /admin/students?studyProgramId=` (admin prodi tetap terkunci). Backend 236/236, Flutter analyze bersih 89/89. |
