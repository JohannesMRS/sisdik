# SISDIK — Desain Keamanan

> Dokumen hidup: diisi bertahap, dilengkapi di Phase 6.

## 1. Pemetaan Fitur ke Prinsip
| Prinsip | Mekanisme | Fase | Bukti Uji |
|---|---|---|---|
| Confidentiality | JWT + sesi, RBAC, filter kepemilikan di query, respons 404 | 2–4 | (isi di Phase 6) |
| Integrity | Validasi zod, parameterized query, validasi upload, SHA-256 file, FK/constraint, audit log | 1–4 | |
| Availability | Backup mingguan `pg_dump`, uji restore, error handling DB | 6 | |
| Cryptography | Argon2id (password), SHA-256 (token biometric & integritas file), HS256 (JWT) | 2–5 | Backend 35/35 test lulus; Flutter analyze/test lulus |
| Biometric | Native Face Recognition via `local_auth` + token perangkat | 5 | Endpoint dan secure storage telah diimplementasikan; uji Face HP tertunda manual |
| Integrity / Confidentiality | Matriks endpoint dan role backend | 2–6 | `npm test`: 35/35 lulus pada 2026-11-30 |
| Availability / Mobile | Error state dan validasi parsing model | 3–6 | `flutter analyze && flutter test`: bersih, 2/2 lulus pada 2026-11-30 |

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
- Demo berjalan lokal tanpa HTTPS; di produksi wajib TLS.
- Backup mingguan berarti potensi kehilangan data hingga 7 hari; sistem nyata perlu lebih sering.
- Tidak ada refresh token; sesi 30 menit lalu login ulang.
- Rate limit login mati secara default sesuai PRD (dapat diaktifkan lewat flag).
- Secure storage melindungi token di perangkat, namun perangkat yang di-root tetap risiko.
- Face kamera lokal Phase 5B bukan autentikasi biometrik produksi: matcher kini memakai YuNet (deteksi + landmark untuk pelurusan wajah) dan SFace (vektor ciri 128 dimensi, cosine similarity, ambang 0,50; rekomendasi resmi 0,363 dinaikkan karena margin wajah lain terlalu tipis) menggantikan LBPH yang false-reject di threshold 30 dan false-accept di threshold 90. Liveness sederhana (D-22): server memberi arah toleh kiri/kanan acak sekali pakai (60 detik); foto lurus dan foto menoleh harus sama-sama cocok dengan template, dan perubahan yaw (posisi hidung relatif titik tengah mata, minimal 0,12) harus searah tantangan. Ini menahan foto cetak/foto diam, tetapi rekaman video pemilik yang menoleh masih dapat lolos. Jangan gunakan sebagai satu-satunya kontrol akses di produksi.

## 4. Hasil Uji Perangkat Biometric
- Perangkat: Infinix X6858.
- Android: 15 (API 35).
- Hasil: `getAvailableBiometrics` tidak memuat `BiometricType.face` pada perangkat ini.
- Keputusan: mempertahankan Face-only sesuai D-08; toggle dan tombol login wajah disembunyikan, login password tetap normal.
- Ganti password (aplikasi) dan reset password (script) mencabut sesi, token biometric, dan data wajah `face_credentials`.
- Template LBPH lama (`model_version` `opencv-lbph-*`) berisi crop wajah grayscale 200×200; baris ini tetap ada walau sudah `revoked_at` dan harus dihapus agar database tidak menyimpan citra wajah. Database demo `sisdik` sudah dibersihkan 2026-12-02 (15 baris LBPH dihapus).
- Uji HP 2026-12-01 (YuNet + SFace + liveness toleh, Infinix X6858): pemilik 9 percobaan, similarity 0,876–0,959; wajah teman dengan NIM pemilik ditolak (0,318 lurus / 0,211 menoleh, saat itu ambang 0,363 → dinaikkan ke 0,50). Liveness: toleh sesuai arah lolos (yaw_delta 0,232–0,368); arah salah (−0,339), tidak menoleh (−0,017/−0,005), toleh sangat kecil (0,101) dan foto wajah di layar HP lain ditolak (`FACE_LIVENESS_FAILED`). Satu percobaan berakhir HTTP 400 (wajah tidak terdeteksi) tanpa skenario tercatat. Sampel impostor baru satu orang.
- Phase 5B demo lokal (riwayat awal): FastAPI/OpenCV LBPH di port 8001; health `/health` lulus; backend 35/35 test lulus; Flutter analyze dan 2 widget test lulus. Migrasi dan uji selfie fisik belum dilakukan.