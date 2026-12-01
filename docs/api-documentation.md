# SISDIK — Dokumentasi API (Rencana Kontrak)

Base path: `/api/v1`. Format respons dan error: lihat `docs/context.md` bagian 6.
Kolom **Auth**: `-` publik, `JWT` butuh token, `S` mahasiswa, `L` dosen. Semua endpoint privat diblokir bila `must_change_password=true` (kecuali ditandai ★).

**Status:** perbarui kolom Status saat endpoint selesai (⬜ belum, ✅ selesai).

## Umum
| Method | Path | Auth | Fungsi | Status |
|---|---|---|---|---|
| GET | /health | - | Cek server dan koneksi DB | ⬜ |

## Auth dan Profil (Phase 2)
| Method | Path | Auth | Fungsi | Status |
|---|---|---|---|---|
| POST | /auth/login | - | Body `{identifier, password}` → `{token, expiresAt, user}` | ✅ |
| POST | /auth/logout ★ | JWT | Cabut sesi saat ini → `{data: null}` | ✅ |
| POST | /auth/change-password ★ | JWT | `{currentPassword, newPassword, confirmPassword}`, cabut semua sesi → `{data: null}` | ✅ |
| POST | /auth/forgot-password | - | `{identifier}`, selalu balasan generik → `{data: {}}` | ✅ |
| GET | /me ★ | JWT | Profil sendiri + `mustChangePassword`, `biometricEnabled` untuk perangkat dari query `deviceId`, dan `faceEnrolled` | ✅ |
| GET | /me/password-histories | JWT | Riwayat (tanggal, jenis) | ✅ |

### Kontrak Auth
- `expiresAt` berupa string ISO 8601 UTC, misalnya `2026-11-25T16:59:00Z`.
- `user` pada login dan `/me` menggunakan `role: "student" | "lecturer"` dan `identifier` sebagai NIM/NIP.
- Login pada mahasiswa mengembalikan profil: `{id, identifier, role, name, nim, mustChangePassword}`. Login pada dosen mengembalikan: `{id, identifier, role, name, nip, mustChangePassword}`. IPK tidak ada pada respons login; IPK mahasiswa tersedia pada `/me`.
- `/me` mengembalikan profil berdasarkan role:
  - mahasiswa: `{id, identifier, role, name, nim, gpa, mustChangePassword, biometricEnabled, faceEnrolled}`;
  - dosen: `{id, identifier, role, name, nip, mustChangePassword, biometricEnabled, faceEnrolled}`.
- `faceEnrolled` bernilai `true` bila akun punya data wajah Face kamera aktif (tidak terikat perangkat).
- `gpa` pada mahasiswa memakai angka desimal dan ditampilkan UI dua angka di belakang koma. `biometricEnabled` bernilai boolean dan hanya dihitung untuk `deviceId` yang dikirim sebagai query, misalnya `GET /me?deviceId=<uuid>`.
- Semua sukses tetap menggunakan format `{ "data": ... }` pada `context.md`.
- `POST /auth/login` mengembalikan `INVALID_CREDENTIALS` untuk identifier atau password salah. Akun tidak aktif juga menggunakan `INVALID_CREDENTIALS` agar respons tidak membocorkan status akun.
- `POST /auth/change-password` menerima perubahan ketika `mustChangePassword=true` dan mencabut semua sesi. Password baru harus memenuhi kebijakan dari `prd-addendum.md`: min 8 karakter, mengandung huruf dan angka, tidak sama dengan password lama atau identifier, maks 72 karakter.
- `VALIDATION_ERROR` mengirim detail validasi per field. Field yang digunakan: `currentPassword`, `newPassword`, dan `confirmPassword`.
- `POST /auth/forgot-password` selalu sukses dengan respons generik untuk akun terdaftar maupun tidak terdaftar; UI tidak boleh menampilkan data dari respons backend.

## Mahasiswa (Phase 3)
| Method | Path | Auth | Fungsi | Status |
|---|---|---|---|---|
| GET | /student/home/assignments | S | Tugas terbaru sesuai D-12 | ✅ |
| GET | /student/courses | S | Daftar MK, dikelompokkan per semester | ✅ |
| GET | /student/courses/:courseId | S | Detail MK + jadwal + daftar tugas | ✅ |
| GET | /student/assignments/:assignmentId | S | Detail tugas + status | ✅ |
| POST | /student/assignments/:assignmentId/submissions | S | Upload (`multipart/form-data`, field `file`) | ✅ |
| GET | /student/assignments/:assignmentId/submissions | S | Riwayat pengumpulan sendiri | ✅ |

## Dosen (Phase 4)
| Method | Path | Auth | Fungsi | Status |
|---|---|---|---|---|
| GET | /lecturer/home/assignments | L | Tugas buatannya + jumlah pengumpulan | ✅ |
| GET | /lecturer/courses | L | MK yang diampu + jadwal | ✅ |
| GET | /lecturer/courses/:courseId/assignments | L | Tugas pada MK | ✅ |
| POST | /lecturer/courses/:courseId/assignments | L | Buat tugas `{title, description, deadline}` | ✅ |
| PUT | /lecturer/assignments/:assignmentId | L | Ubah tugas | ✅ |
| DELETE | /lecturer/assignments/:assignmentId | L | Hapus (ditolak bila sudah ada pengumpulan) | ✅ |
| GET | /lecturer/assignments/:assignmentId/submissions | L | Daftar pengumpulan (nama, NIM, waktu, status) | ✅ |
| GET | /lecturer/submissions/:submissionId/file | L | Unduh file (cek MK diampu) | ✅ |

## Biometric (Phase 5)
| Method | Path | Auth | Fungsi | Status |
|---|---|---|---|---|
| POST | /auth/biometric/enable | JWT | `{deviceId}` → `{token, expiresAt}` (sekali tampil) | ✅ |
| DELETE | /auth/biometric | JWT | `{deviceId}`, nonaktifkan | ✅ |
| POST | /auth/biometric/login | - | `{identifier, deviceId, token}` → seperti login | ✅ |

### Biometric wajah berbasis kamera (Phase 5B)
| Method | Path | Auth | Fungsi | Status |
|---|---|---|---|---|
| POST | /auth/face/enroll | JWT | Upload tepat 5 sampel selfie JPEG/PNG (maks. 2 MB per foto, 10 MB total) dari pose berbeda; latih dan simpan template lokal | ✅ |
| GET | /auth/face/status | - | Status face service lokal → `{available: boolean}` (cek `/health` FastAPI, timeout 2 detik; selalu 200) | ✅ |
| POST | /auth/face/challenge | - | Tantangan liveness sekali pakai → `{challengeId, direction: left\|right, expiresInSeconds: 60}` | ✅ |
| POST | /auth/face/verify | - | Multipart `{identifier, challengeId, selfie (lurus), selfieTurn (menoleh sesuai direction)}` → login seperti password | ✅ |
| DELETE | /auth/face | JWT | Cabut enrollment wajah akun | ✅ |

- Enable/disable memakai session JWT aktif dan memeriksa `requirePasswordChanged`.
- Foto selfie untuk endpoint Face maksimal 2 MB per file.
- Token acak 32 byte dikembalikan sekali; database hanya menyimpan SHA-256 dan masa berlaku 30 hari.
- Login invalid memakai status `401 BIOMETRIC_INVALID` dan pesan fallback password.
- Face 5B hanya untuk demo lokal. Foto tidak disimpan permanen; server menyimpan vektor ciri SFace (bukan foto) untuk pencocokan. Template LBPH lama ditolak oleh face service dengan pesan agar pengguna mendaftar ulang wajah (`400 FACE_RECOGNITION_FAILED`).
- `POST /auth/change-password` juga mencabut data wajah aktif; pengguna harus mendaftar ulang wajah.
- Liveness: challenge disimpan di memori Express, hangus setelah 60 detik dan langsung dihapus saat dipakai (berhasil atau gagal). Error: `401 FACE_CHALLENGE_INVALID` (tidak dikenal/kedaluwarsa/sudah dipakai), `401 FACE_INVALID` (salah satu foto tidak cocok dengan template), `401 FACE_LIVENESS_FAILED` (arah toleh tidak sesuai). Klien meminta challenge baru untuk mencoba lagi.
- Jika layanan Face lokal offline, endpoint enroll/verify mengembalikan `503 FACE_SERVICE_UNAVAILABLE`; gunakan login password.