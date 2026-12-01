# Redesign Academic Blue — Rencana Implementasi

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Merombak seluruh UI Flutter SISDIK ke identitas Academic Blue (`design.md`), menambah foto profil sungguhan dan program studi, tanpa regresi fungsi maupun keamanan.

**Architecture:** Fondasi dulu: token theme + komponen bersama di `lib/core/`, lalu layar dirombak per kelompok (auth → mahasiswa → dosen → Face). Backend menambah migrasi 6 (foto + CHECK prodi), endpoint `/me/photo` yang memproses foto dengan `sharp`, serta `studyProgram` pada profil. Logika bisnis, API lama, dan alur keamanan tidak diubah.

**Tech Stack:** Flutter (Material 3, provider, go_router, dio), Express CommonJS + PostgreSQL, `sharp` (baru, backend), `image_picker` (baru, Flutter), Jest + supertest, flutter_test.

**Spec:** `docs/superpowers/specs/2026-12-02-redesign-academic-blue-design.md`

## Global Constraints
- **Tidak ada `git add`/`git commit` otomatis.** Langkah "Serahkan" = laporkan file berubah + usulan pesan commit; pengguna yang commit.
- **Perintah yang mengubah database `sisdik` (migrate, set-program) dijalankan pengguna.** `npm test` boleh memigrasi `sisdik_test` otomatis (sudah disetujui).
- Komentar kode Bahasa Indonesia; query parameterized + zod; identitas hanya dari JWT; migrasi baru, bukan edit migrasi lama.
- Light mode saja; **tanpa badge**; animasi hanya yang disetujui (ilustrasi login B, transisi halaman ±200 ms, tekan tombol).
- Warna: Primary `#2563EB`, Primary Dark `#1E40AF`, Primary Light `#DBEAFE`, Background `#F8FAFC`, Surface `#FFFFFF`, Text `#0F172A`, Text Secondary `#64748B`, Border `#E2E8F0`, Success `#16A34A`, Warning `#F59E0B`, Error `#DC2626`.
- Tipografi: Manrope (heading Bold, subheading/button SemiBold, navigasi Medium), IBM Plex Sans (body Regular, info akademik Medium). Ukuran 24/18/16/14/12; tombol 14.
- Radius: kartu 16, tombol 12, input 12. Spacing kelipatan 4/8. Shadow sangat tipis.
- Ikon: `Icons.*_rounded` bawaan Flutter.
- Prodi sah: `Manajemen Informatika`, `Teknik Komputer`, `Teknologi Rekayasa Perangkat Lunak`, `Teknologi Rekayasa Multimedia Grafis` (atau `NULL`).
- Foto: JPEG/PNG ≤ 2 MB, magic bytes dicek, `sharp` rotate → potong tengah persegi → 512×512 → JPEG q85, metadata dibuang, `limitInputPixels` 40.000.000; disimpan `uploads/profile-photos/<uuid>.jpg`; hanya pemilik yang bisa mengakses.
- Setiap tugas diakhiri: `cd backend-api && npm test` dan/atau `cd mobile_app && flutter analyze && flutter test` hijau. Baseline: backend 86, Flutter 20.

## Review Focus
1. **PNG transparan** diunggah → hasil JPEG dengan latar putih, bukan hitam (test di Task 3).
2. **Gambar berdimensi raksasa / file bukan gambar berekstensi .jpg** → `400 FILE_TYPE_NOT_ALLOWED`, server tidak crash (test di Task 3).
3. **Kolom foto terisi tetapi file hilang di disk** → `GET /me/photo` 404, aplikasi menampilkan inisial (test di Task 3 dan Task 5).
4. **Nama untuk inisial**: satu kata, banyak spasi, kosong/null → `B`, `BM`, `?` tanpa error (test di Task 5).
5. **Layar kecil 360×640 dan teks diperbesar 1.3×** → Login (ilustrasi + form) tidak overflow (test di Task 6).

---

### Task 1: Migrasi 6 — kolom foto dan CHECK program studi

**Files:**
- Create: `backend-api/db/migrations/6_profile_photos.sql`
- Create: `backend-api/tests/db/migration6.db.test.js`
- Modify: `docs/database-design.md` (tabel `users`, `students`, bagian Migrasi)

**Interfaces:**
- Produces: kolom `users.photo_filename VARCHAR(100) NULL`, `users.photo_updated_at TIMESTAMPTZ NULL`; constraint `students_study_program_check` (`study_program IS NULL OR study_program IN (…4 prodi…)`).

- [ ] **Step 1: Tulis test gagal** `migration6.db.test.js` (pakai `openTestTransaction` dari `tests/helpers/test-db.js`):
  - `kolom foto ada dan boleh NULL` — `SELECT photo_filename, photo_updated_at FROM users LIMIT 0` tidak error.
  - `prodi sah diterima` — insert student dengan `'Teknik Komputer'` berhasil.
  - `prodi di luar daftar ditolak` — insert `'Manajemen Informatik'` → `rejects` dengan `code: '23514'`.
- [ ] **Step 2: Jalankan** `cd backend-api && npx jest tests/db/migration6.db.test.js` → FAIL (kolom tidak ada).
- [ ] **Step 3: Tulis migrasi** format `-- Up Migration` / `-- Down Migration`; Down menghapus constraint lalu kedua kolom.
- [ ] **Step 4: Jalankan** `npx jest tests/db/migration6.db.test.js` → PASS (globalSetup memigrasi `sisdik_test`), lalu `npm test` → 86 + 3 lulus.
- [ ] **Step 5: Minta pengguna** menjalankan `cd backend-api && npm run migrate:up` (ke `sisdik`) dan melaporkan hasilnya; perbarui `database-design.md`.
- [ ] **Step 6: Serahkan** — usulan: `feat: migrasi 6 kolom foto profil dan CHECK program studi`.

### Task 2: Program studi — utilitas, script admin, dan API profil

**Files:**
- Create: `backend-api/src/utils/studyProgram.js`, `backend-api/scripts/set-program.js`, `backend-api/tests/studyProgram.test.js`
- Modify: `backend-api/src/modules/auth/service.js` (`findUserWithProfile`, `getProfile`, `buildUser`, serta query `biometricLogin` dan `verifyFace` — keduanya memilih `s.full_name, s.gpa` sendiri lalu memanggil `buildUser`; tanpa `s.study_program` di sana login wajah/biometric akan mengirim `studyProgram: null`), `backend-api/scripts/create-user.js`, `backend-api/scripts/import-users.js`, `backend-api/package.json` (script `set-program`), `backend-api/tests/db/security.db.test.js`
- Docs: `README.md` bagian 3, `docs/api-documentation.md` (Kontrak Auth)

**Interfaces:**
- Produces: `STUDY_PROGRAMS: readonly string[]` (4 nilai, urutan seperti Global Constraints); `isValidStudyProgram(value: unknown): boolean`; field respons `studyProgram: string | null` pada login & `GET /me` mahasiswa; audit `STUDY_PROGRAM_SET` (metadata `{ studyProgram }`, tanpa identifier).
- CLI: `npm run set-program -- --identifier <NIM> --program "<prodi>"` (argumen dipisah spasi; mengikuti `parseArgs` di `create-user.js`); `create-user` menerima `--program` opsional; CSV `import-users` kolom `program` opsional.

- [ ] **Step 1: Test unit gagal** `studyProgram.test.js`: 4 nilai sah → `true`; `'Manajemen Informatik'`, `''`, `null`, `' Teknik Komputer'` → `false` (tidak di-trim diam-diam).
- [ ] **Step 2: Test DB gagal** di `security.db.test.js`: buat mahasiswa dengan `study_program = 'Teknik Komputer'`; `GET /me` → `studyProgram === 'Teknik Komputer'`; login → `user.studyProgram` sama; upload dengan field `studyProgram=Teknik Komputer` pada mahasiswa lain yang `NULL` tidak mengubah kolom.
- [ ] **Step 3: Jalankan** `npx jest tests/studyProgram.test.js tests/db/security.db.test.js` → FAIL.
- [ ] **Step 4: Implementasi** utilitas; tambah `s.study_program` ke dua query profil dan `studyProgram` ke `buildUser` (hanya role student); script menolak nilai tidak sah dengan pesan berisi daftar 4 prodi sebelum membuka koneksi DB; `set-program` hanya untuk role student, update + audit dalam satu transaksi, keluar kode 1 bila NIM tidak ditemukan.
- [ ] **Step 5: Jalankan** `npm test` → semua lulus. Uji manual `node scripts/set-program.js --identifier X --program "Salah"` → pesan error, tanpa koneksi DB.
- [ ] **Step 6: Minta pengguna** menjalankan `set-program` untuk `2301001` dan `2405102085`.
- [ ] **Step 7: Serahkan** — usulan: `feat: program studi dibatasi 4 prodi, script admin, dan studyProgram di profil`.

### Task 3: Foto profil — backend

**Files:**
- Create: `backend-api/src/utils/profilePhoto.js`, `backend-api/tests/profilePhoto.test.js`, `backend-api/tests/db/profile-photo.db.test.js`
- Modify: `backend-api/package.json` (dependensi `sharp`), `backend-api/src/modules/auth/{routes,controller,service}.js`, `backend-api/src/middlewares/errorHandler.js` (bila perlu kode baru), `.gitignore` (pastikan `backend-api/uploads/*` tetap ter-ignore — sudah)
- Docs: `docs/api-documentation.md`, `docs/security-design.md` (baris Confidentiality/Integrity)

**Interfaces:**
- Produces:
  - `processProfilePhoto(buffer: Buffer): Promise<Buffer>` — validasi magic bytes JPEG (`FF D8 FF`) / PNG (`89 50 4E 47`), lalu `sharp(buffer, { limitInputPixels: 40_000_000 }).rotate().resize(512, 512, { fit: 'cover', position: 'centre' }).flatten({ background: '#ffffff' }).jpeg({ quality: 85 })`; melempar `publicError(400, 'FILE_TYPE_NOT_ALLOWED', 'Foto harus berupa JPEG atau PNG yang valid.')` bila tidak valid/gagal didekode.
  - `PUT /api/v1/me/photo` (multipart `photo`, multer memory, 2 MB, `authenticate` + `requirePasswordChanged`) → `200 {data: {hasPhoto: true, photoUpdatedAt}}`; `400 VALIDATION_ERROR` bila tanpa file; `413 FILE_TOO_LARGE` ("Ukuran foto maksimal 2 MB.").
  - `GET /api/v1/me/photo` → `200 image/jpeg`, `Cache-Control: private, no-store`; `404 NOT_FOUND` bila kolom kosong **atau** file hilang.
  - `DELETE /api/v1/me/photo` → `200 {data: {hasPhoto: false, photoUpdatedAt: null}}` (idempoten).
  - `GET /me` menambah `hasPhoto: boolean`, `photoUpdatedAt: string | null` (respons login tidak perlu; Flutter memanggil `GET /me`/`loadPhoto()` setelah login).
  - Audit `PROFILE_PHOTO_UPDATED`, `PROFILE_PHOTO_DELETED` (tanpa metadata file).

- [ ] **Step 1: Pasang dependensi** `cd backend-api && npm install sharp` → `node -e "require('sharp')"` tanpa error.
- [ ] **Step 2: Test unit gagal** `profilePhoto.test.js` (buat gambar uji dengan `sharp({create: …})`):
  - JPEG 1200×800 dengan EXIF + GPS (`.withMetadata({ exif: { IFD0: {...}, GPS: {...} } })`) → hasil 512×512, `sharp(out).metadata()` tanpa `exif`.
  - PNG 300×300 transparan → hasil JPEG, piksel sudut berwarna putih (`raw()` → nilai ≥ 250).
  - Buffer teks `'bukan gambar'` dan PNG header palsu → `rejects` `{status: 400, code: 'FILE_TYPE_NOT_ALLOWED'}`.
  - PNG 9000×9000 (melebihi 40 juta piksel) → `rejects` 400.
- [ ] **Step 3: Test DB gagal** `profile-photo.db.test.js` (pola `security.db.test.js`, bersihkan `uploads/profile-photos/` milik test di `afterAll`):
  - unggah → `GET /me` `hasPhoto: true`; `GET /me/photo` 200 `image/jpeg` 512×512.
  - unggah kedua → file lama tidak ada lagi di disk.
  - pengguna B dengan tokennya hanya mendapat fotonya sendiri / 404; tidak ada route menerima ID pengguna lain (`GET /me/photo/<id>` → 404 rute).
  - hapus file di disk manual lalu `GET /me/photo` → 404.
  - `DELETE` → `hasPhoto: false`, file terhapus; `DELETE` lagi → 200.
  - file 2,5 MB → 413; tanpa file → 400; `.exe` berganti nama `.jpg` → 400.
  - audit `PROFILE_PHOTO_UPDATED` dan `PROFILE_PHOTO_DELETED` ada.
- [ ] **Step 4: Jalankan** kedua test → FAIL.
- [ ] **Step 5: Implementasi** utilitas, route + controller + service. Tulis file baru dulu, update kolom, baru hapus file lama (bila update DB gagal, hapus file baru).
- [ ] **Step 6: Jalankan** `npm test` → semua lulus.
- [ ] **Step 7: Serahkan** — usulan: `feat: foto profil dengan sharp (512x512, tanpa metadata/GPS), hanya pemilik`.

### Task 4: Fondasi visual Flutter — token, font, transisi, komponen bersama

**Files:**
- Create: `mobile_app/assets/fonts/Manrope-Medium.ttf`, `mobile_app/assets/fonts/IBMPlexSans-Medium.ttf` (unduh dari Google Fonts, OFL), `mobile_app/lib/core/widgets/section_header.dart`, `info_tile.dart`, `app_bottom_nav.dart`, `mobile_app/test/core_widgets_test.dart`
- Modify: `mobile_app/pubspec.yaml` (font weight 500), `mobile_app/lib/core/theme/app_theme.dart`, semua file di `lib/core/widgets/`, `mobile_app/lib/routes/app_router.dart` (transisi), `mobile_app/lib/features/main_shell_screen.dart` (pakai `AppBottomNav`)

**Interfaces:**
- Produces (dipakai Task 5–9):
  - `AppColors` (konstanta warna Global Constraints: `primary, primaryDark, primaryLight, background, surface, textPrimary, textSecondary, border, success, warning, error`). `AppTheme.accent/success/...` lama tetap ada sebagai alias agar layar yang belum dirombak tidak rusak.
  - `AppSpacing` (`xs 4, sm 8, md 12, lg 16, xl 24, xxl 32`), `AppRadius` (`card 16, button 12, input 12`).
  - `AppText` (`pageHeading` 24 Manrope w700, `sectionHeading` 18 w700, `cardHeading` 16 w600, `body` 14 IBM Plex w400, `bodyMedium` 14 w500, `support` 12 w400 textSecondary).
  - `SectionHeader({required String title, String? actionLabel, VoidCallback? onAction})`
  - `InfoTile({required String label, required String value, IconData? icon})`
  - `AppBottomNav({required int currentIndex, required ValueChanged<int> onTap})` — 3 tab `Home`, `Courses`, `Profile`, ikon `home_rounded`, `menu_book_rounded`, `person_rounded`.
  - `EmptyState` ditambah `IconData icon = Icons.inbox_rounded`; `ErrorState` ditambah ikon `error_outline_rounded` (parameter lama tetap).
  - `PrimaryButton` mengecil ke skala 0.97 saat ditekan (AnimatedScale 100 ms).
  - Transisi: helper `Page<void> fadeSlidePage(GoRouterState state, Widget child)` di `app_router.dart` (fade + geser 8% ke atas, 200 ms) dipakai semua `GoRoute`.
- [ ] **Step 1: Test gagal** `core_widgets_test.dart`: `SectionHeader` menampilkan judul dan aksi memanggil callback; `InfoTile` menampilkan label/nilai; `AppBottomNav` 3 label dan `onTap(2)` saat "Profile" diketuk; `EmptyState` lama (tanpa ikon) masih bisa dibuat; `AppTheme.light.textTheme`/font family = `IBMPlexSans`.
- [ ] **Step 2: Jalankan** `flutter test test/core_widgets_test.dart` → FAIL.
- [ ] **Step 3: Implementasi** token, font, komponen, transisi; `MainShellScreen` memakai `AppBottomNav` (logika role/index tidak berubah).
- [ ] **Step 4: Jalankan** `flutter analyze && flutter test` → bersih, 20 lama + baru lulus.
- [ ] **Step 5: Serahkan** — usulan: `feat(ui): token Academic Blue, font Medium, transisi, dan komponen bersama`.

### Task 5: Foto profil — Flutter (`ProfileAvatar`, unggah/hapus)

**Files:**
- Create: `mobile_app/lib/core/widgets/profile_avatar.dart`, `mobile_app/lib/features/profile/profile_photo_sheet.dart`, `mobile_app/test/profile_avatar_test.dart`
- Modify: `mobile_app/pubspec.yaml` (`image_picker`), `mobile_app/lib/core/formatters.dart` (`initials`), `mobile_app/lib/providers/auth_provider.dart`, `mobile_app/android/app/src/main/AndroidManifest.xml` (bila `image_picker` butuh entri)

**Interfaces:**
- Consumes: endpoint Task 3; `AppColors`/`AppText` Task 4.
- Produces:
  - `String initials(String? name)` — maks 2 huruf kapital dari kata pertama & terakhir; kosong/null → `'?'`.
  - `AuthProvider`: `Uint8List? photoBytes`; `Future<void> loadPhoto()` (GET bila `user['hasPhoto'] == true`, 404 → `photoBytes = null` tanpa error); `Future<void> uploadPhoto(List<int> bytes, String filename)`; `Future<void> deletePhoto()`; keduanya memperbarui `user['hasPhoto']`, `user['photoUpdatedAt']`, `photoBytes`, lalu `notifyListeners()`. `loadPhoto()` dipanggil setelah login/initialize; `photoBytes` dikosongkan saat logout/expire.
  - `ProfileAvatar({required String? name, Uint8List? photo, double size = 40})` — `Image.memory` dengan `errorBuilder` → inisial di lingkaran `primaryLight`, teks `primary` Manrope w700.
  - `ProfilePhotoSheet.show(BuildContext)` — `AppBottomSheet` berisi "Ambil foto", "Pilih dari galeri", "Hapus foto" (hanya bila ada foto); error memakai `ApiClient.mapError`.
- [ ] **Step 1: Test gagal**: `initials('Budi')=='B'`, `initials('  Budi   Mahasiswa  Santoso ')=='BS'`, `initials('')=='?'`, `initials(null)=='?'`; `ProfileAvatar` tanpa foto menampilkan `BM`; dengan bytes rusak menampilkan inisial (bukan error); `AuthProvider.loadPhoto` saat server 404 → `photoBytes == null` (mock Dio adapter seperti test `mapError`).
- [ ] **Step 2: Jalankan** → FAIL.
- [ ] **Step 3: Implementasi.** `image_picker` dengan `maxWidth/maxHeight 2048` hanya untuk mengurangi ukuran kirim; validasi tetap di server.
- [ ] **Step 4: Jalankan** `flutter analyze && flutter test` → lulus.
- [ ] **Step 5: Serahkan** — usulan: `feat(ui): ProfileAvatar dan unggah/hapus foto profil`.

### Task 6: Layar auth + ilustrasi login

**Files:**
- Create: `mobile_app/lib/features/auth/widgets/login_illustration.dart`, `mobile_app/test/auth_screens_test.dart`
- Modify: `splash_screen.dart`, `login_screen.dart`, `forgot_password_screen.dart`, `change_password_screen.dart`, `session_expired_screen.dart` di `lib/features/auth/`

**Interfaces:**
- Consumes: Task 4 komponen/token.
- Produces: `LoginIllustration({double height = 150})` — `CustomPainter` + satu `AnimationController` 3 detik berulang: halaman kanan buku berbalik (scaleX 1 → −1 → 1), toga naik-turun 8 px dan miring ±4°, 3 titik berkelip; warna `primary`, `primaryDark`, `primaryLight`, tali toga `warning`. `TickerMode`/`dispose` mematikan animasi saat layar tidak aktif.
- Login: ilustrasi → logo "SISDIK" (Manrope 28 w800 primary) → tagline "Sistem Informasi Akademik" → field NIM/NIP & Password → Masuk → Lupa password? → tombol wajah (logika visibilitas tidak berubah). Logo+form muncul fade+naik 16 px (400 ms, form tertunda 150 ms).
- Ganti Password: tiap aturan = ikon `check_circle_rounded` (success) / `radio_button_unchecked_rounded` (textSecondary) + teks; teks aturan tidak berubah.
- [ ] **Step 1: Test gagal** `auth_screens_test.dart`: Login menampilkan `LoginIllustration`, "SISDIK", "Masuk", "Lupa password?"; **Review Focus 5**: `tester.view.physicalSize = Size(360, 640)`, `devicePixelRatio = 1`, `textScaler 1.3` → `tester.takeException()` null (tanpa overflow); Ganti Password: aturan terpenuhi menampilkan ikon `check_circle_rounded`. Test lama `Layar login SISDIK ditampilkan` tetap lulus.
- [ ] **Step 2: Jalankan** → FAIL.
- [ ] **Step 3: Implementasi** kelima layar; login boleh `SingleChildScrollView` agar tidak overflow.
- [ ] **Step 4: Jalankan** `flutter analyze && flutter test` → lulus.
- [ ] **Step 5: Serahkan** — usulan: `feat(ui): layar auth Academic Blue dan ilustrasi login beranimasi`.

### Task 7: Layar mahasiswa

**Files:**
- Modify: `lib/features/student/{home_screen,courses_screen,course_detail_screen,assignment_detail_screen,profile_screen}.dart`, `lib/features/auth/face_enrollment_section.dart` (gaya saja)
- Create: `mobile_app/test/student_screens_test.dart`

**Interfaces:**
- Consumes: `ProfileAvatar`, `ProfilePhotoSheet`, `AuthProvider.photoBytes`, `SectionHeader`, `InfoTile`, `AppText`, formatter yang sudah ada (`formatSchedule`, `formatDateTime`, `formatGpa`).
- Produces: `String greeting(DateTime now)` di `lib/core/formatters.dart` — 04:00–10:59 "Selamat pagi", 11:00–14:59 "Selamat siang", 15:00–17:59 "Selamat sore", selain itu "Selamat malam".
- Dashboard: avatar 44 + "Selamat pagi," + nama (pageHeading) → kartu info (`InfoTile` NIM, Prodi `studyProgram ?? '-'`, IPK) → `SectionHeader('Tugas terbaru')` → kartu tugas (kode·nama MK support, judul cardHeading, deadline dengan ikon `schedule_rounded`, status lewat `StatusText`). Data profil dari `AuthProvider.user` + `GET /me` yang sudah dipanggil Profil (tambahkan pemanggilan di Home bila `studyProgram` belum ada).
- Mata Kuliah: list per semester (`SectionHeader('Semester N')`), nama MK utama, kode sekunder, satu baris jadwal.
- Profil: avatar 96 + "Ganti foto" (membuka `ProfilePhotoSheet`) → nama → NIM · Prodi · IPK (`InfoTile`) → `SectionHeader('Keamanan')` → Ganti Password, Biometric, `FaceEnrollmentSection` → Keluar. Riwayat password tetap ada di bawah Keamanan.
- [ ] **Step 1: Test gagal**: `greeting` 4 batas jam (`DateTime(2026,1,1,4)`, `10:59`, `11:00`, `14:59`, `15:00`, `17:59`, `18:00`, `03:59`); Profil menampilkan prodi atau `-` dan tombol "Ganti foto"; Dashboard menampilkan "Tugas terbaru" dan empty state saat tanpa tugas (data via `AuthProvider` palsu + service yang bisa diganti — tambahkan parameter `StudentService? service` opsional pada screen bila belum ada).
- [ ] **Step 2: Jalankan** → FAIL.
- [ ] **Step 3: Implementasi** kelima layar; semua state skeleton/error/empty tetap.
- [ ] **Step 4: Jalankan** `flutter analyze && flutter test` → lulus.
- [ ] **Step 5: Serahkan** — usulan: `feat(ui): layar mahasiswa Academic Blue dengan foto dan prodi`.

### Task 8: Layar dosen

**Files:**
- Modify: `lib/features/lecturer/{lecturer_home_screen,lecturer_courses_screen,lecturer_course_detail_screen,submission_list_screen,assignment_form_screen,lecturer_profile_screen}.dart`
- Create: `mobile_app/test/lecturer_screens_test.dart`

**Interfaces:**
- Consumes: sama seperti Task 7 (`greeting`, `ProfileAvatar`, `ProfilePhotoSheet`, komponen Task 4).
- Dashboard dosen: avatar + sapaan + nama → kartu info (`InfoTile` NIP, "Mata kuliah diampu" = jumlah dari `getCourses()`) → `SectionHeader('Tugas yang Anda buat')` → kartu tugas + jumlah pengumpulan (ikon `assignment_turned_in_rounded`, tanpa badge).
- Pengumpulan: kartu per mahasiswa (nama, NIM, waktu kirim), aksi buka file ikon `download_rounded`; Ubah/Hapus Tugas sebagai `SecondaryButton` / tombol merah. Muat ulang setelah ubah/hapus tetap.
- Form Tugas: field berjudul, tombol deadline dengan ikon `event_rounded`.
- Profil dosen: seperti Profil mahasiswa tanpa IPK/Prodi.
- [ ] **Step 1: Test gagal**: Dashboard dosen menampilkan "Tugas yang Anda buat" dan "Mata kuliah diampu"; Pengumpulan menampilkan empty state "Belum ada mahasiswa yang mengumpulkan."; Profil dosen tanpa label IPK.
- [ ] **Step 2: Jalankan** → FAIL.
- [ ] **Step 3: Implementasi** keenam layar.
- [ ] **Step 4: Jalankan** `flutter analyze && flutter test` → lulus.
- [ ] **Step 5: Serahkan** — usulan: `feat(ui): layar dosen Academic Blue`.

### Task 9: Layar Face (kamera) dan pembersihan gaya

**Files:**
- Modify: `lib/features/auth/face_camera_screen.dart`, `lib/features/auth/face_enrollment_section.dart`
- Test: `mobile_app/test/widget_test.dart` (test Face yang ada tetap lulus)

**Interfaces:**
- Consumes: komponen Task 4.
- Kamera: preview dalam kartu radius 16 dengan bingkai oval panduan wajah (garis `primary` 2 px), indikator langkah "Langkah X dari Y" sebagai titik progres, instruksi (`AppText.sectionHeading`), pesan error dengan ikon `error_outline_rounded`. Teks instruksi, alur enroll 5 pose, dan liveness tidak berubah.
- [ ] **Step 1:** Tambah test: `FaceEnrollmentSection` versi baru tetap menampilkan teks status, tombol, dan pesan offline yang sama (test yang ada sudah mencakup — pastikan masih lulus setelah gaya berubah).
- [ ] **Step 2: Implementasi** gaya; `grep -rn "Color(0x" lib/features` → hanya warna lewat `AppColors` (ganti sisa literal).
- [ ] **Step 3: Jalankan** `flutter analyze && flutter test` → lulus.
- [ ] **Step 4: Serahkan** — usulan: `feat(ui): layar Face Academic Blue`.

### Task 10: Dokumentasi dan verifikasi akhir

**Files:**
- Modify: `docs/ui-screens.md` (semua layar sesuai rombakan, bagian foto & prodi), `docs/phases/design.md` (bagian "Keputusan yang Disepakati / Rekomendasi / Perlu Konfirmasi"), `.github/copilot-instructions.md` (animasi yang disetujui; ikon rounded; font Medium), `docs/context.md` (Design System), `docs/progres.md`, `README.md` (skenario demo: foto & prodi; jumlah test)

- [ ] **Step 1:** Perbarui dokumen di atas; tidak ada klaim tanpa bukti.
- [ ] **Step 2: Verifikasi** `cd backend-api && npm test`, `cd mobile_app && flutter analyze && flutter test` → semua hijau; catat jumlah test.
- [ ] **Step 3: Minta pengguna uji HP**: login (ilustrasi bergerak, tanpa overflow), Dashboard & Profil mahasiswa (prodi, foto unggah/ganti/hapus, inisial), layar dosen, Face enroll + login liveness, satu foto dengan lokasi GPS diunggah lalu `GET /me/photo` diperiksa tanpa EXIF (`exiftool` atau `identify -verbose`).
- [ ] **Step 4: Serahkan** — usulan: `docs: redesign Academic Blue, foto profil, dan prodi`.
