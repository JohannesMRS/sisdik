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
# Setiap Minggu 02:00
0 2 * * 0 /home/USER/sisdik/backend-api/scripts/backup.sh >> /home/USER/sisdik-backups/backup.log 2>&1
```

## 3. Keterbatasan yang Diketahui (jujur untuk demo)
- Demo berjalan lokal tanpa HTTPS; di produksi wajib TLS.
- Backup mingguan berarti potensi kehilangan data hingga 7 hari; sistem nyata perlu lebih sering.
- Tidak ada refresh token; sesi 30 menit lalu login ulang.
- Rate limit login mati secara default sesuai PRD (dapat diaktifkan lewat flag).
- Secure storage melindungi token di perangkat, namun perangkat yang di-root tetap risiko.
- Face kamera lokal Phase 5B bukan autentikasi biometrik produksi: LBPH satu-kamera tidak memiliki liveness dan threshold harus diuji dengan sampel genuine serta impostor. Pernah ada threshold 90 yang terlalu permisif; kini matcher membandingkan pose terdaftar secara terpisah dengan threshold 30. Jangan gunakan sebagai satu-satunya kontrol akses di produksi.

## 4. Hasil Uji Perangkat Biometric
- Perangkat: Infinix X6858.
- Android: 15 (API 35).
- Hasil: `getAvailableBiometrics` tidak memuat `BiometricType.face` pada perangkat ini.
- Keputusan: mempertahankan Face-only sesuai D-08; toggle dan tombol login wajah disembunyikan, login password tetap normal.
- Phase 5B demo lokal: FastAPI/OpenCV LBPH di port 8001; health `/health` lulus; backend 35/35 test lulus; Flutter analyze dan 2 widget test lulus. Migrasi dan uji selfie fisik belum dilakukan.