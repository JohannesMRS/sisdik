# SISDIK — Desain Keamanan

> Status per 2026-12-02 (Phase 6). Bukti otomatis: `cd backend-api && npm test` (167 test, lulus dari database uji kosong; database uji `sisdik_test`, data di-rollback) dan `cd mobile_app && flutter test` (74 test). Role admin ditambahkan 2026-12-02. Bukti manual: uji HP Infinix X6858 dan uji restore.

## 1. Pemetaan Fitur ke Prinsip Keamanan
| Prinsip | Mekanisme | Bukti uji |
|---|---|---|
| **Confidentiality** | JWT HS256 + tabel `sessions` (revokasi), RBAC `requireRole`, filter kepemilikan di setiap query (`class_members` dengan `removed_at IS NULL`, `class_lecturers`), 404 untuk data milik orang lain, `ACCESS_DENIED` di audit | `tests/db/security.db.test.js` › Confidentiality (mahasiswa A → kelas/tugas/riwayat/upload B = 404; dosen A → kelas dosen B = 404); `lecturer.db.test.js` (dosen bukan pengampu = 404, tim pengampu boleh); `student-classes.db.test.js` (mahasiswa yang dikeluarkan tidak lagi melihat kelas/tugas/lampiran); nilai & jawaban hanya untuk dosen pengampu kelas dan mahasiswa pemiliknya: `grading.db.test.js` (dosen luar 404 + `ACCESS_DENIED`, mahasiswa 403), `class-meeting.db.test.js`; `student.test.js`, `lecturer.test.js` (403 lintas role) |
| **Confidentiality** (admin) | RBAC `requireRole('admin')` + `requirePasswordChanged` pada semua `/admin/*`; akun admin tidak bisa dikelola lewat API; nonaktif/reset mencabut sesi, biometric, dan data wajah seketika; password awal/reset = NIM/NIP dengan wajib ganti (kebijakan menolak password baru = NIM/NIP) | `admin-study-programs.db.test.js` (401/403/`PASSWORD_CHANGE_REQUIRED`); `admin-accounts.db.test.js` (token lama 401 setelah nonaktif/reset, akun admin → 404, body `role/password/isActive` diabaikan) |
| **Confidentiality** (admin bercakupan) | `loadAdminScope` membaca cakupan admin dari DB di setiap request; admin prodi hanya mengakses data prodinya (filter di setiap query), data prodi lain → 404 + audit `ACCESS_DENIED`; aksi tingkat jurusan (periode, admin prodi, jabatan, dosen, prodi, MK Umum) → 403 untuk admin prodi; import CSV semua-atau-tidak dengan validasi per baris | `admin-scope.db.test.js`, `admin-periods.db.test.js`, `admin-class-groups.db.test.js`, `admin-positions.db.test.js`, `admin-import.db.test.js` |
| **Integrity** (data akademik) | Riwayat tugas tidak bisa hilang: MK/prodi yang dipakai kelas tidak bisa dihapus (409), kelas bertugas tidak bisa dihapus (`CLASS_HAS_ASSIGNMENTS`), anggota dikeluarkan secara soft (`removed_at`), tepat satu koordinator per kelas (indeks unik parsial), MK kelas divalidasi per semester & prodi rombel; semua perubahan admin di `audit_logs` (`ADMIN_*`) | `admin-courses.db.test.js`, `admin-classes.db.test.js`, `admin-study-programs.db.test.js`, `migration9.db.test.js`; pengumpulan hanya sekali (409 `ALREADY_SUBMITTED`, dijamin indeks unik) dan setiap perubahan nilai tercatat `GRADE_SAVED {from, to}`: `student-submission.db.test.js`, `grading.db.test.js`, `migration11.db.test.js` |
| **Confidentiality** (sesi) | Token ditolak bila tanpa/rusak/kedaluwarsa/`alg: none`/payload diubah/rahasia lain; logout & ganti password mencabut sesi | `security.db.test.js` › JWT (6 skenario 401), Revokasi (`TOKEN_REVOKED` setelah logout dan ganti password) |
| **Integrity** (input) | Validasi `zod`, query parameterized `$1…`, field identitas hanya dari JWT, body tambahan diabaikan; D-20: `helmet`, CORS tertutup, body JSON maks 100 KB | `security.db.test.js` › Integrity: `gpa/role/userId/identifier` di body diabaikan, dosen tidak bisa memalsukan pembuat/MK, SQL injection di login/ID/judul tidak berpengaruh; `student.test.js` (tidak ada endpoint ubah NIM/IPK); `http-hardening.test.js` (CORS tertutup, body > 100 KB → 413, JSON rusak → 400, tanpa `x-powered-by`) |
| **Integrity** (file) | Validasi ekstensi + MIME + magic bytes satu utilitas (`fileValidation.js`): pengumpulan PDF/DOCX/PPTX/ZIP, lampiran soal dosen PDF/DOCX/PPTX (satu file per tugas, ganti = file lama dihapus setelah transaksi berhasil); batas 10 MB, tolak setelah deadline, nama file acak di disk, SHA-256 dicek saat unduh, nama asli UTF-8 + header RFC 6266; audit `ASSIGNMENT_ATTACHMENT_UPLOADED/REMOVED/DOWNLOADED` | `fileValidation.test.js`; `lecturer.db.test.js` (lampiran unggah/ganti/hapus/unduh); `student.test.js` (`.exe`, PDF palsu, > 10 MB, lewat deadline); `security.db.test.js` (SHA-256 unduh = upload, nama `Laporan—final.pdf` utuh); `filename.test.js` |
| **Confidentiality** (foto profil) | Foto hanya diakses pemiliknya lewat `/me/photo` (identitas dari JWT, tanpa parameter ID), `Cache-Control: private, no-store`, metadata EXIF/GPS dibuang server, nama file acak di luar folder publik | `profile-photo.db.test.js` (hanya foto sendiri, rute per-ID 404, file lama terhapus, file hilang → 404, validasi 400/413, audit); `profilePhoto.test.js` (512×512, EXIF/GPS hilang, PNG transparan latar putih, file palsu & bom dekompresi ditolak) |
| **Integrity** (audit) | `audit_logs` untuk event D-17 tanpa data sensitif | `security.db.test.js` › Audit (event utama ada; metadata tanpa password, token, hash) |
| **Integrity** (presensi) | Kode 6 digit `crypto.randomInt`, dicek dengan hash SHA-256 `sessionId:kode` + `timingSafeEqual`; batas 5 kode salah per mahasiswa per sesi (429); hanya dosen pengampu yang melihat kode, kode dihapus saat sesi tutup dan tidak pernah masuk audit; check-in hanya untuk anggota aktif (404 lainnya); satu catatan per mahasiswa per sesi (PK + `ON CONFLICT`); wajah opsional per sesi memakai embedding akun yang login + liveness tantangan sekali pakai; perubahan status manual tercatat `ATTENDANCE_STATUS_CHANGED {from, to}` | `attendance-lecturer.db.test.js`, `attendance-student.db.test.js` (kode salah → 429 ke-6, gagal wajah tidak menambah percobaan, check-in bersamaan → 201 + 409, embedding milik pengguna login), `migration12.db.test.js` |
| **Integrity** (nilai resmi) | Nilai hanya diisi dosen pengampu, dikunci & diajukan koordinator, disahkan Kaprodi aktif prodinya (403 `NOT_KAPRODI`); setelah diajukan tidak bisa diubah (`BATCH_LOCKED`), koreksi hanya lewat revisi yang diputuskan Kaprodi; IPK dihitung dari batch `approved` saja (tidak ada input IPK); CHECK DB memaku huruf ↔ bobot ↔ angka; import CSV admin semua-atau-tidak dan tetap butuh pengesahan; semua perubahan di audit (`FINAL_GRADE_SAVED`, `GRADE_REVISED {from, to}`, `GRADE_BATCH_*`, `GRADE_IMPORT_*`) | `grades-lecturer.db.test.js`, `grades-kaprodi.db.test.js`, `grades-import.db.test.js`, `academic-record.db.test.js`, `migration13.db.test.js`, `grade-scale.test.js` |
| **Integrity** (jadwal) & **Confidentiality** (pengumuman) | Bentrok ruang dijamin *exclusion constraint* DB (balapan dua admin → 409, bukan 500), bentrok dosen/rombel dicek dalam transaksi termasuk saat pengampu diganti; admin hanya menjadwalkan kelas di cakupannya. Penerima pengumuman dihitung dari profil saat dibaca (pindah rombel / dikeluarkan dari kelas = tidak lagi melihat); penulis divalidasi terhadap cakupannya (prodi lain 404 + `ACCESS_DENIED`); isi teks polos di aplikasi, hanya tautan `https://` yang bisa dibuka; kalender hanya ditulis admin jurusan | `schedules.db.test.js`, `migration14.db.test.js`, `announcements.db.test.js`, `calendar.db.test.js`; Flutter `announcements_test.dart` (HTML & `javascript:` tidak aktif) |
| **Confidentiality** (profil & kontak) & **Accountability** (aktivitas, peringatan) | Edit profil sendiri dengan allowlist kolom (`.strict()`), gelar/jenis kelamin hanya admin; email/WA dikirim hanya bila `canSeeContact` (pemilik, admin dalam cakupan, dosen pengampu periode aktif / dosen wali ↔ mahasiswanya), selain itu properti tidak dikirim; akun nonaktif 404 seperti tidak ada; audit `PROFILE_UPDATED` hanya nama kolom. Log aktivitas hanya `user_id` dari JWT, allowlist aksi, tanpa metadata mentah. Peringatan login gagal berulang (≥ 5/15 menit per akun & per IP), akun nonaktif, kode presensi terkunci; admin prodi hanya mahasiswa prodinya, peringatan IP hanya admin jurusan; alasan login gagal hanya di audit, respons tetap generik | `profile.db.test.js`, `profile-schema.test.js`, `activity.db.test.js`, `security-alerts.db.test.js`, `migration15.db.test.js`; Flutter `profile_test.dart`, `activity_alerts_test.dart` |
| **Availability** | Backup mingguan `pg_dump` (cron Minggu 20:00) ke partisi lain, uji restore, pool `pg` dengan timeout dan handler `error` (koneksi terputus tidak mematikan Express), `503` generik saat DB mati, error 5xx dicatat di server | Uji restore 2026-12-02 (bagian 2, semua tabel identik); `health.test.js` (503 tanpa detail DB); `pool-resilience.db.test.js` (semua koneksi diputus server → proses hidup, `/health` pulih tanpa restart); uji HP PostgreSQL dimatikan (bagian 5) |
| **Cryptography** | Argon2id (`memoryCost 19456`, `timeCost 2`, `parallelism 1`) untuk password; SHA-256 untuk token biometric dan integritas file; JWT HS256 dengan algoritma dikunci; `crypto.randomBytes`/`randomUUID` untuk token, `jti`, challenge | `security.db.test.js` › Password (hash `$argon2id$`, salt berbeda untuk password sama); `password.test.js` (kebijakan); JWT `alg: none` dan rahasia lain ditolak |
| **Biometric** | (a) Native `local_auth` + token perangkat (hash SHA-256, 30 hari); (b) Face kamera lokal: YuNet + SFace (ambang 0,50) + liveness tantangan toleh; data wajah dicabut saat ganti password/hapus | `face.test.js`, `face-revocation.test.js` (challenge sekali pakai, liveness, pencabutan); uji HP Phase 5 (bagian 4) |

## 2. Contoh Jadwal Backup (cron)
```
# Setiap Minggu 20:00 (saat laptop biasanya menyala); DATABASE_URL dibaca dari backend-api/.env
0 20 * * 0 /mnt/data/Polmed/mobiledev/sisdik/backend-api/scripts/backup.sh >> /mnt/data/Polmed/mobiledev/database_backup/backup.log 2>&1
```
Lokasi backup `/mnt/data/Polmed/mobiledev/database_backup` berada di partisi `/dev/nvme0n1p5`, berbeda dari data PostgreSQL `/var/lib/postgresql/18/main` di `/dev/nvme0n1p3` (D-18). Keduanya masih di SSD fisik yang sama; kerusakan disk tetap menghilangkan keduanya, sehingga salinan berkala ke flashdisk/penyimpanan eksternal disarankan.

### Hasil uji backup & restore (2026-12-02)
- Backup: `database_backup/sisdik-20261202-011405.dump` (pg_dump format custom, 58 KB) dan `uploads-20261202-011405.tar.gz` (4 file PDF).
- Restore ke database kosong `sisdik_restore_test` lewat `scripts/restore.sh`; `restore.sh` menolak database yang tidak berakhiran `_restore_test`.

| Tabel | Restore | Sumber `sisdik` |
|---|---|---|
| users | 4 | 4 |
| courses | 3 | 3 |
| student_courses | 6 | 6 |
| lecturer_courses | 3 | 3 |
| assignments | 3 | 3 |
| assignment_submissions | 3 | 3 |
| biometric_credentials | 0 | 0 |
| face_credentials | 5 | 5 |
| audit_logs | 322 | 322 |

Hasil: semua jumlah baris identik, restore terbukti berhasil.

## 3. Keterbatasan yang Diketahui (jujur untuk demo)
- Challenge liveness disimpan di memori proses Express: cukup untuk satu instance demo, hilang saat server restart.
- Demo berjalan lokal tanpa HTTPS; di produksi wajib TLS.
- Backup mingguan berarti potensi kehilangan data hingga 7 hari; sistem nyata perlu lebih sering.
- Tidak ada refresh token; sesi 30 menit lalu login ulang.
- Pengesahan nilai belum memakai tanda tangan digital; jejaknya hanya `audit_logs` dan kolom `reviewed_by/at`.
- Pengumuman belum memakai notifikasi push; penerima hanya melihatnya saat membuka aplikasi.
- Rate limit login mati secara default sesuai PRD (dapat diaktifkan lewat flag).
- Secure storage melindungi token di perangkat, namun perangkat yang di-root tetap risiko.
- Face kamera lokal Phase 5B bukan autentikasi biometrik produksi: matcher kini memakai YuNet (deteksi + landmark untuk pelurusan wajah) dan SFace (vektor ciri 128 dimensi, cosine similarity, ambang 0,50; rekomendasi resmi 0,363 dinaikkan karena margin wajah lain terlalu tipis) menggantikan LBPH yang false-reject di threshold 30 dan false-accept di threshold 90. Liveness sederhana (D-22): server memberi arah toleh kiri/kanan acak sekali pakai (60 detik); foto lurus dan foto menoleh harus sama-sama cocok dengan template, dan perubahan yaw (posisi hidung relatif titik tengah mata, minimal 0,12) harus searah tantangan. Ini menahan foto cetak/foto diam, tetapi rekaman video pemilik yang menoleh masih dapat lolos. Jangan gunakan sebagai satu-satunya kontrol akses di produksi.

## 4. Hasil Uji Perangkat Biometric
- Perangkat: Infinix X6858.
- Android: 15 (API 35).
- Hasil: `getAvailableBiometrics` tidak memuat `BiometricType.face` pada perangkat ini.
- Keputusan: mempertahankan Face-only sesuai D-08; toggle dan tombol login wajah disembunyikan, login password tetap normal. Sebagai alternatif untuk perangkat ini dibuat Face kamera lokal (D-22, Phase 5B).
- Ganti password (aplikasi) dan reset password (script) mencabut sesi, token biometric, dan data wajah `face_credentials`.
- Template LBPH lama (`model_version` `opencv-lbph-*`) berisi crop wajah grayscale 200×200; baris ini tetap ada walau sudah `revoked_at` dan harus dihapus agar database tidak menyimpan citra wajah. Database demo `sisdik` sudah dibersihkan 2026-12-02 (15 baris LBPH dihapus).
- Uji HP 2026-12-01 (YuNet + SFace + liveness toleh, Infinix X6858): pemilik 9 percobaan, similarity 0,876–0,959; wajah teman dengan NIM pemilik ditolak (0,318 lurus / 0,211 menoleh, saat itu ambang 0,363 → dinaikkan ke 0,50). Liveness: toleh sesuai arah lolos (yaw_delta 0,232–0,368); arah salah (−0,339), tidak menoleh (−0,017/−0,005), toleh sangat kecil (0,101) dan foto wajah di layar HP lain ditolak (`FACE_LIVENESS_FAILED`). Satu percobaan berakhir HTTP 400 (wajah tidak terdeteksi) tanpa skenario tercatat. Sampel impostor baru satu orang.
- Phase 5B demo lokal (riwayat awal): FastAPI/OpenCV LBPH di port 8001; health `/health` lulus; backend 35/35 test lulus; Flutter analyze dan 2 widget test lulus. Migrasi dan uji selfie fisik belum dilakukan.
## 5. Hasil Uji Demo Penuh di HP
### PostgreSQL dimatikan (matriks Availability) — 2026-12-02, Infinix X6858
- `sudo systemctl stop postgresql` (cluster `18-main` → `down`).
- Aplikasi menampilkan *"Terjadi gangguan pada server. Coba lagi sebentar lagi."* tanpa crash.
- `GET /api/v1/health` → `503 {"error":{"code":"SERVICE_UNAVAILABLE","message":"Layanan database tidak tersedia.","details":[]}}` (tanpa detail database).
- `sudo systemctl start postgresql` → `/health` kembali `ok/db up`; proses Express tetap sama (uptime ±4 jam, tidak di-restart), membuktikan perbaikan `pool.on('error')`.

### Skenario demo penuh
2026-12-02, Infinix X6858: skenario demo `README.md` langkah 1–10 (login & Argon2id, confidentiality mahasiswa, validasi upload, alur dosen dan unduhan, role, Face kamera + liveness, revokasi, availability, audit, test otomatis) dijalankan dari awal sampai akhir tanpa error (dilaporkan pengguna). Langkah 8 PostgreSQL dimatikan diuji sebelumnya pada hari yang sama (di atas).
