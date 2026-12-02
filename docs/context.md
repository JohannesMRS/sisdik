# SISDIK — File Konteks

Dokumen ini adalah ringkasan konteks proyek untuk developer dan AI agent. Sumber detail: `docs/requirements.md` (PRD) dan `docs/prd-addendum.md`.

## 1. Ringkasan
Aplikasi mobile akademik untuk **mahasiswa**, **dosen**, dan **admin/staf akademik**: lihat mata kuliah, lihat dan kumpulkan tugas, profil, login password + biometric (Face Recognition native). Admin mengelola akun, prodi, IPK, mata kuliah, dosen pengampu, dan MK mahasiswa per semester dari aplikasi yang sama. Pendekatan MVP, berjalan lokal untuk demonstrasi.

Tujuan keamanan yang harus terlihat jelas: **CIA Triad, Biometric Security, Cryptography**.

## 2. Tech Stack
| Komponen | Pilihan |
|---|---|
| Mobile | Flutter (Android sebagai target utama) |
| Backend | Express.js (Node.js LTS), REST API |
| Database | PostgreSQL, driver `pg`, tanpa ORM |
| Migrasi | `node-pg-migrate` (file SQL di `backend-api/db/migrations`) |
| Auth | JWT (HS256, 30 menit) + tabel `sessions` untuk pencabutan |
| Hash password | Argon2id (`argon2`) |
| Validasi | `zod` |
| Upload | `multer` |
| Keamanan HTTP | `helmet`, `cors` |
| Test backend | `jest` + `supertest` |
| Flutter packages | `provider`, `go_router`, `dio`, `flutter_secure_storage`, `local_auth`, `file_picker`, `shimmer`, `intl` |

## 3. Struktur Repo
```
sisdik/
├── .github/copilot-instructions.md
├── .vscode/launch.json
├── backend-api/
│   ├── db/migrations/        # SQL migrasi
│   ├── scripts/              # CLI: create-user (termasuk admin pertama), import-users, reset-password, backup, restore
│   ├── src/{config,middlewares,modules,utils}/ , app.js, server.js
│   ├── uploads/              # file tugas (di-gitignore, tidak di-serve statis)
│   └── tests/
├── mobile_app/               # nama folder pakai underscore (aturan nama package Dart)
│   └── lib/{core,config,data,models,services,providers,routes,features}
└── docs/
```
Fitur Flutter: `auth`, `home`, `courses`, `assignments`, `profile`, `biometric`.

## 4. Environment Pengembangan
- OS Ubuntu, editor VS Code, tanpa Android Studio (SDK via command-line tools).
- Target uji: HP Android fisik via USB. Jalankan `adb reverse tcp:3000 tcp:3000` setiap kabel dicolok ulang.
- Base URL:
  - HP fisik + `adb reverse`: `http://localhost:3000/api/v1`
  - HP fisik lewat WiFi: `http://<IP-laptop>:3000/api/v1`
  - Emulator: `http://10.0.2.2:3000/api/v1`
- Dikirim lewat `--dart-define=API_URL=...` (sudah ada di `.vscode/launch.json`).
- Zona waktu: database menyimpan `TIMESTAMPTZ` (UTC), UI menampilkan WIB.

## 5. Role dan Hak Akses (ringkas)
| | Mahasiswa | Dosen | Admin |
|---|---|---|---|
| Login | NIM + password | NIP + password | ID admin + password |
| Mata kuliah | Hanya yang diambil (read-only) | Hanya yang diampu (read-only) | CRUD MK, atur dosen pengampu & MK mahasiswa per semester |
| Tugas | Lihat + kumpulkan untuk MK miliknya | Buat/ubah/hapus untuk MK yang diampu, lihat pengumpulan | Tidak ada |
| Profil | Nama, NIM, prodi, IPK (read-only) | Nama, NIP | Nama, ID |
| Akun & prodi | — | — | CRUD akun mahasiswa/dosen (nonaktif = hapus), reset password, CRUD prodi |
| Nilai | Tidak ada (penilaian manual) | Tidak ada | IPK diisi manual |

## 6. Konvensi API
- Prefix: `/api/v1`. Route dipisah per role: `/auth/*`, `/me/*`, `/student/*`, `/lecturer/*`, `/admin/*`.
- Sukses: `{ "data": ... }`
- Gagal: `{ "error": { "code": "UPPER_SNAKE", "message": "pesan untuk manusia", "details": [...] } }`
- Kode status: 400 validasi, 401 tidak terautentikasi/token tidak valid, 403 role salah atau data bukan miliknya (atau 404 untuk menyembunyikan keberadaan data), 404 tidak ditemukan, 409 konflik, 413 file terlalu besar, 500 error server (pesan generik, detail hanya di log).
- Kode error penting: `INVALID_CREDENTIALS`, `TOKEN_EXPIRED`, `TOKEN_REVOKED`, `PASSWORD_CHANGE_REQUIRED`, `FORBIDDEN`, `VALIDATION_ERROR`, `DEADLINE_PASSED`, `FILE_TYPE_NOT_ALLOWED`.
- Waktu dalam format ISO 8601 UTC.
- ID memakai UUID, kecuali `audit_logs`.

## 7. Desain Keamanan (ringkas)
- Login → backend verifikasi Argon2id → buat baris `sessions` (id = `jti`) → kirim JWT berisi `sub`, `role`, `jti`, `exp` (tanpa data pribadi).
- Setiap request privat: verifikasi tanda tangan, `exp`, lalu cek `sessions.revoked_at IS NULL` dan `expires_at > now()`.
- Logout: set `revoked_at`. Ganti password: cabut semua sesi dan semua kredensial biometric user.
- Argon2id: `memoryCost 19456`, `timeCost 2`, `parallelism 1` (rekomendasi minimum OWASP).
- `JWT_SECRET` minimal 32 karakter acak, algoritma dikunci HS256 saat verifikasi.
- Biometric: lihat addendum D-07 (token perangkat terpisah, bukan JWT yang diperpanjang).
- Audit log untuk event penting (login berhasil/gagal, logout, ganti/reset password, biometric on/off, upload/hapus/ubah tugas, akses ditolak).

## 8. Design System
Rancangan tiap layar: `docs/ui-screens.md`.

- Gaya: Clean & Minimalist, **Light Mode saja**.
- Identitas: **Design System v2** — kertas hangat, tinta navy, aksen amber (`docs/DESIGN_SYSTEM.md`, menggantikan Academic Blue di `docs/phases/design.md`). Token di `lib/core/theme/app_theme.dart`; komponen tidak memakai hex mentah.
- Warna (`AppColors`): paper `#F6F5F1` (latar), surface `#FFFFFF`, surfaceSunken `#EFEDE8`, ink `#1B1F24` (teks), inkMuted `#565B63` (teks sekunder), hairline `#DEDBD3` (garis pemisah), outline `#8C8F94` (tepi input), navy `#1E3A5F` (aksi/aktif), navyPressed `#152B47`, navySoft `#E4EAF1`, amber `#B45309` (perlu tindakan), success `#15803D`, danger `#B42318`. Semua teks ≥ 4.5:1, tepi kontrol ≥ 3:1. Navy hanya untuk yang bisa ditekan; amber hanya untuk hal yang perlu ditindaklanjuti.
- Font (`AppText`): **Crimson Pro** SemiBold untuk judul ≥ 22 (`display` 28, `title` 22); **Atkinson Hyperlegible Next** 400–700 untuk UI dan isi (`heading` 18, `body`/`bodyStrong`/`bodyMedium` 16, `label` 14, `caption` 13, `overline` 12); **Atkinson Hyperlegible Mono** untuk NIM, NIP, kode MK, IPK, jam (`data` 15, `dataLarge` 28, `dataCaption` 13, angka tabular). Teks isi tidak di bawah 13. Di-bundle di `assets/fonts` (OFL, lisensi `OFL-*.txt`).
- Spasi `AppSpacing` kelipatan 4 (`s4`…`s48`), gutter halaman 20, jarak antarbagian 32, target sentuh ≥ 48. Radius `AppRadius` sm 6 / md 8 (tombol, input) / lg 12 (grup, dialog, sheet). Tanpa shadow pada kartu/grup; shadow hanya untuk lapisan melayang. Ikon Material rounded: outline untuk umum, terisi untuk tab aktif dan status selesai; tanpa kotak/lingkaran berwarna di belakang ikon.
- Komponen bersama (`lib/core/widgets/`): **ListGroup/ListRow** (satu permukaan per kelompok item, pengganti satu kartu per item), **KeyValue/KeyValueRow** (label + nilai tanpa ikon), **AssignmentRow** (baris tugas dengan kolom tanggal deadline), PrimaryButton (satu per layar), SecondaryButton, AppTextField (`monospace` untuk NIM/NIP), AppCard (hanya blok tunggal), SectionHeader, StatusText, AssignmentStatus, ProfileAvatar, AppBottomNav, StepDots, FadeSlideIn, EmptyState, ErrorState, SkeletonBox/Card, ConfirmDialog, AppBottomSheet. `InfoTile` hanya pembungkus lama untuk `KeyValue`.
- **Tidak memakai badge.** Status memakai ikon + teks + warna (tidak hanya warna).
- Animasi: ilustrasi login, transisi halaman halus, muncul bertahap (280 ms, geser 8 px), tekan tombol (skala 0.98) — disetujui 2026-12-02. Semua mati saat pengguna mengaktifkan *reduce motion*.
- Empty state contoh: "Tidak ada tugas untuk saat ini."

## 9. Out of Scope
Registrasi mandiri, KRS, pembayaran UKT, chat, pembuatan akun admin di aplikasi, jadwal kuliah oleh admin, mode offline, hitung IPK/nilai otomatis, pemilihan mata kuliah oleh mahasiswa, Dark Mode, notifikasi push, penilaian tugas.

## 10. Perintah Umum
```bash
# Backend
cd backend-api && npm run dev
npm run migrate:up
npm run create-user -- --role student --identifier 2301001 --name "Budi" --password Awal12345   # argumen dipisah spasi
npm run reset-password -- --identifier 2301001
npm test          # migrasi otomatis ke sisdik_test (atau TEST_DATABASE_URL berakhiran _test), data di-rollback
npm run test:db   # hanya test database

# Mobile (dari root repo, di VS Code tekan F5 dengan launch.json)
adb reverse tcp:3000 tcp:3000
cd mobile_app && flutter run --dart-define=API_URL=http://localhost:3000/api/v1
```

## 11. Prinsip
Security First, Backend as Source of Truth, Separation of Concerns, Modular, Minimalist UI, MVP First (tidak menambah fitur tanpa persetujuan), Documentation.