# Fase 4B Profil, Log Aktivitas, Peringatan Keamanan: Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Fase 4B menambahkan tiga hal:
- profil diperluas (gelar, jenis kelamin, bio, email, WA) dengan kontak yang terbatas per hubungan;
- log aktivitas pribadi selama 90 hari;
- peringatan keamanan login/presensi untuk admin dalam cakupannya.

**Architecture:**
- Kolom profil ditambahkan langsung ke tabel peran (migrasi 15).
- Log aktivitas dan peringatan dihitung saat dibaca dari `audit_logs` (tanpa tabel baru), dengan bantuan indeks baru.
- Modul backend baru `src/modules/profile/` menangani profil sendiri, profil orang lain, dan aktivitas. File `src/modules/admin/security-alerts.service.js` menangani peringatan.
- Di Flutter ada `ProfileService` baru, layar profil orang lain, layar aktivitas, dan layar peringatan.

**Tech Stack:** Node/Express 5, zod 4, pg, jest + supertest; Flutter, Provider, Dio, go_router, url_launcher (sudah ada di pubspec, ^6.3.3).

**Spec:** `docs/superpowers/specs/2026-12-15-fase-4b-profil-log-design.md`

## Global Constraints
- Tanpa auto-commit. Setiap task berhenti dengan daftar file dan pesan commit, lalu menunggu pengguna menjawab "sudah commit".
- Backend: selalu `npm test` (runInBand), jangan `npx jest`. Migrasi test DB: `set -a && . ./.env && set +a && export DATABASE_URL=${DATABASE_URL%/*}/sisdik_test && npm run migrate:up`.
- Tanya dulu sebelum migrate/seed DB `sisdik`.
- Jangan `dart format` file lama. Flutter: `flutter analyze && flutter test`.
- Validasi profil:
  - email: format email, ≤ 120 karakter, lowercase, `""` berarti null;
  - phone: terima `08…`/`+62…`/`62…`, normalisasi ke `62…`, 10–15 digit, `""` berarti null;
  - bio: ≤ 300 karakter, di-trim;
  - gender: `L`/`P`/null;
  - gelar depan ≤ 30, gelar belakang ≤ 60, tanpa karakter kontrol.
- Ambang peringatan: ≥ 5 `LOGIN_FAILED` dalam jendela 15 menit. `days` 1–30 (default 7). Log aktivitas 90 hari, `limit` 1–50 (default 20).
- Metadata audit `PROFILE_UPDATED` hanya `{fields: [...]}`, tanpa nilai.
- Semua teks UI dalam Bahasa Indonesia.

## Review Focus
1. Mahasiswa A meminta `/users/<mahasiswa B>/profile`: email/phone tidak ada di respons. Diuji di Task 2.
2. Dosen yang hanya mengampu kelas di periode *nonaktif* tidak melihat kontak mahasiswa. Diuji di Task 2.
3. Input WA `0812-3456-7890` (dengan strip/spasi) dinormalisasi ke `6281234567890`, bukan ditolak. Diuji di Task 2 (unit `normalizePhone`).
4. `LOGIN_FAILED` untuk identifier yang tidak ada di `users` tetap terhitung di peringatan per-IP tetapi tidak di per-akun, dan program admin tidak melihatnya. Diuji di Task 3.
5. Log aktivitas tidak pernah mengirim metadata mentah (`metadata`, `score`, kode). Diuji di Task 3 dengan assert `not.toHaveProperty('metadata')`.

---

### Task 1: Migrasi 15

**Files:**
- Create: `backend-api/db/migrations/15_profile_activity.sql`
- Test: `backend-api/tests/migration15.db.test.js`

**Interfaces:**
- Produces: kolom `gender, bio, email, phone` di `students`, `lecturers`, `admins`; `lecturers.academic_title_prefix`, `lecturers.academic_title_suffix`; indeks `idx_audit_action_time`, `idx_audit_ip_time`.

- [ ] **Step 1: Write the failing test.** Ikuti pola `migration14.db.test.js`. Test yang ditulis:
  - kolom-kolom di atas ada di `information_schema.columns`;
  - insert `gender='X'` ke `students` gagal dengan check violation (`23514`);
  - kedua indeks ada di `pg_indexes`.
- [ ] **Step 2:** `npm test -- migration15` → FAIL (kolom tidak ada).
- [ ] **Step 3: Tulis migrasi.**
  - `ALTER TABLE` untuk tiap tabel: `gender CHAR(1) CHECK (gender IN ('L','P'))`, `bio VARCHAR(300)`, `email VARCHAR(120)`, `phone VARCHAR(20)`; plus kedua kolom gelar di `lecturers`.
  - `CREATE INDEX idx_audit_action_time ON audit_logs(action, created_at DESC)`.
  - `CREATE INDEX idx_audit_ip_time ON audit_logs(ip_address, created_at DESC) WHERE action = 'LOGIN_FAILED'`.
  - Ikuti format up/down migrasi 14.
- [ ] **Step 4:** Migrasikan test DB, lalu `npm test` → semua PASS.
- [ ] **Step 5: Commit (oleh pengguna):** `feat: migrasi 15 kolom profil dan indeks audit`

### Task 2: Backend profil dan kontak

**Files:**
- Create: `backend-api/src/modules/profile/{schema.js,service.js,controller.js,routes.js,contact.js}`
- Modify: `src/app.js` (mount routes), `src/modules/auth/service.js` (`findUserWithProfile` dan bentuk `/auth/me` menyertakan kolom baru), `src/modules/admin/schema.js` (`studentUpdateSchema`, `lecturerUpdateSchema` + field baru), `src/modules/admin/students.service.js`/`lecturers.service.js` (atau file tempat `updateStudent`/`updateLecturer` berada; persist field baru, detail admin mengembalikannya)
- Test: `backend-api/tests/profile.db.test.js`, `backend-api/tests/profile-schema.test.js`

**Interfaces:**
- Produces:
  - `normalizePhone(input: string): string | null`: buang spasi/strip/titik, `0…`→`62…`, `+62`→`62`. Hasil yang bukan `^62\d{8,13}$` membuat zod gagal dengan pesan "Nomor WA tidak valid.".
  - Bagian zod yang bisa dipakai ulang: `profileFields = { gender, bio, email, phone }` dan `titleFields = { academicTitlePrefix, academicTitleSuffix }`, diekspor dari `profile/schema.js`.
  - `canSeeContact(viewer: {id, role}, target: {id, role}): Promise<boolean>` di `profile/contact.js`.
  - Endpoint:
    - `PATCH /auth/me/profile` dengan body `{bio?, email?, phone?}` (zod `.strict()`, minimal satu field) → 200 `{bio, email, phone}`;
    - `GET /users/:id/profile` → `{id, role, fullName, academicTitlePrefix?, academicTitleSuffix?, gender, bio, hasPhoto, studyProgram?, identifier?, email?, phone?}`;
    - `GET /auth/me` sekarang menyertakan `gender, bio, email, phone` (+ gelar untuk dosen).
  - Admin: body `PUT /admin/students/:id` menerima `gender, email, phone`; body `PUT /admin/lecturers/:id` menerima `gender, email, phone, academicTitlePrefix, academicTitleSuffix`.
  - Respons JSON memakai camelCase seperti modul lain.

- [ ] **Step 1: Failing tests (`profile-schema.test.js`, tanpa DB):**
  - `normalizePhone('0812-3456-7890') === '6281234567890'`, `normalizePhone('+62 812 3456 789') === '628123456789'`, `normalizePhone('') === null`, dan `'12345'` membuat parse gagal;
  - email `'Budi@Mail.COM'` → `'budi@mail.com'`;
  - bio 301 karakter gagal;
  - body self dengan `gender` gagal (strict).
- [ ] **Step 2: Failing tests (`profile.db.test.js`):**
  - PATCH `/auth/me/profile` sebagai mahasiswa → 200. GET `/auth/me` memuat email ter-normalisasi. Audit `PROFILE_UPDATED` metadata `{fields:['email','phone']}` (cek lewat query setelah request sukses).
  - PATCH dengan `{gender:'L'}` → 400.
  - `canSeeContact` (lewat GET `/users/:id/profile`):
    - self → ada email;
    - mahasiswa → mahasiswa lain → tidak ada `email`/`phone` (`not.toHaveProperty`);
    - dosen pengampu kelas periode aktif ↔ mahasiswa → ada (dua arah);
    - dosen pengampu kelas periode nonaktif → tidak ada;
    - dosen wali rombel → ada;
    - dosen ↔ dosen → tidak ada;
    - admin prodi A → mahasiswa prodi A ada, prodi B tidak ada;
    - department admin → ada.
  - Target nonaktif → 404. UUID acak → 404. Id bukan UUID → 400.
  - PUT `/admin/lecturers/:id` dengan gelar + gender → GET detail admin mengembalikannya. Program admin PUT email mahasiswa prodinya → 200.
- [ ] **Step 3:** `npm test -- profile` → FAIL.
- [ ] **Step 4: Implementasi.**
  - `canSeeContact` memakai query `EXISTS`:
    - (a) `class_lecturers` × `class_members`/enrolment rombel pada kelas yang periodenya `is_active`; ikuti tabel yang sudah dipakai `schedulesForClasses`;
    - (b) `class_groups.advisor_lecturer_id`;
    - admin: pakai `loadAdminScope` + `isProgramAdmin`, cocokkan prodi target (mahasiswa: `study_program_id`; dosen: department).
  - Route `/users/:id/profile` memakai `authenticate, requirePasswordChanged`.
  - Self-PATCH menulis ke tabel sesuai `req.user.role`.
- [ ] **Step 5:** `npm test` → semua PASS.
- [ ] **Step 6: Commit (oleh pengguna):** `feat: profil diperluas dan kontak terbatas per hubungan`

### Task 3: Backend log aktivitas dan peringatan keamanan

**Files:**
- Create: `backend-api/src/modules/profile/activity.js`, `backend-api/src/modules/admin/security-alerts.service.js`
- Modify: `profile/routes.js` + `controller.js` (`GET /auth/me/activity`), `admin/routes.js` + `admin/controller.js` (`GET /admin/security-alerts`), `auth/service.js` (`login`: metadata `LOGIN_FAILED` ditambah `reason: 'inactive'` bila `user && !user.is_active`, dan `reason: 'password'` bila user aktif tetapi password salah; pesan ke klien tetap sama)
- Test: `backend-api/tests/activity.db.test.js`, `backend-api/tests/security-alerts.db.test.js`

**Interfaces:**
- Consumes: indeks dari Task 1.
- Produces:
  - `GET /auth/me/activity?cursor=<id>&limit=20` → `{items: [{id, action, label, createdAt, ipAddress, summary}], nextCursor: string|null}`.
    - Filter: `user_id = req.user.id`, `created_at > now() - interval '90 days'`, `id < cursor`, action dalam allowlist.
    - `id` dikirim sebagai string (BIGSERIAL).
  - `ACTIVITY_ACTIONS` dan `labelFor(action): string` di `activity.js`.
    - Allowlist: `LOGIN_SUCCESS, LOGIN_FAILED, LOGOUT, PASSWORD_CHANGED, PROFILE_UPDATED`, prefiks `FACE_`, `BIOMETRIC_`, `PROFILE_PHOTO_`, `SUBMISSION_`, `ATTENDANCE_`, `GRADE_`.
    - Label minimal: "Login berhasil", "Login gagal", "Keluar", "Password diubah", "Profil diperbarui". Lainnya pakai fallback per prefiks ("Aktivitas wajah", "Aktivitas biometrik", "Foto profil", "Tugas", "Presensi", "Nilai").
    - `summary` di Fase ini: `null`, atau teks dari `entity_type` saja (mis. "attendance_session" → "Sesi presensi"). Tidak membaca metadata.
  - Catatan: `LOGIN_FAILED` tanpa `user_id` tidak muncul di aktivitas, karena tidak bisa dipastikan pemiliknya.
  - `GET /admin/security-alerts?days=7` → `{items: [{type, label, user: {id, identifier, fullName, studyProgram}|null, ipAddress: string|null, count, firstAt, lastAt}]}`, diurutkan dari `lastAt` terbaru.
  - Jenis peringatan dan label:
    - `LOGIN_BURST_ACCOUNT` "Login gagal berulang pada akun": kelompokkan `LOGIN_FAILED` per `metadata->>'identifier'` yang cocok dengan `users.identifier`;
    - `LOGIN_BURST_IP` "Login gagal berulang dari satu IP": kelompokkan per `ip_address`; hanya department admin;
    - `INACTIVE_LOGIN` "Percobaan login akun nonaktif": `metadata->>'reason' = 'inactive'`, satu baris per akun, count = jumlah;
    - `ATTENDANCE_LOCKOUT` "Kode presensi salah sampai terkunci": `ATTENDANCE_CODE_FAILED` dengan `(metadata->>'attempts')::int >= 5`.
  - Burst: kejadian dikelompokkan dengan window function. Satu peringatan lahir bila ada ≥ 5 kejadian yang `created_at`-nya berjarak ≤ 15 menit dari kejadian ke-1 dalam kelompok itu. Implementasi yang disarankan: `COUNT(*) OVER (PARTITION BY key ORDER BY created_at RANGE BETWEEN CURRENT ROW AND INTERVAL '15 minutes' FOLLOWING) >= 5`, lalu agregasi per key (count total, first/last dalam rentang `days`).
  - Scope: program admin hanya user mahasiswa dengan `study_program_id` = prodinya (pakai `programFilter`). Dosen dan admin hanya untuk department admin.

- [ ] **Step 1: Failing tests (`activity.db.test.js`):**
  - Sisipkan audit langsung untuk user A: `LOGIN_SUCCESS`, `PASSWORD_CHANGED`, `ADMIN_STUDENT_UPDATED`, satu `LOGIN_SUCCESS` berumur 91 hari; plus audit milik user B. GET → hanya 2 item milik A, terbaru dulu, `label === 'Login berhasil'`, tanpa properti `metadata`.
  - Paginasi: 25 item, `limit=20` → 20 item + `nextCursor`. Halaman 2 berisi 5 item, `nextCursor === null`.
  - `limit=0` → 400.
- [ ] **Step 2: Failing tests (`security-alerts.db.test.js`):**
  - 5 `LOGIN_FAILED` untuk identifier mahasiswa prodi A dalam 10 menit → `LOGIN_BURST_ACCOUNT` count 5, untuk department admin dan program admin A. Program admin B tidak melihatnya.
  - 4 kejadian → tidak ada peringatan. 5 kejadian berjarak 20 menit → tidak ada.
  - 5 `LOGIN_FAILED` identifier tak dikenal dari IP `10.0.0.9` → `LOGIN_BURST_IP` untuk department admin, tidak ada untuk program admin, dan tidak ada `LOGIN_BURST_ACCOUNT`.
  - Login ke akun nonaktif (lewat `POST /auth/login`) → audit punya `reason:'inactive'`, peringatan `INACTIVE_LOGIN`, dan respons login tetap 401 `INVALID_CREDENTIALS`.
  - `ATTENDANCE_CODE_FAILED` attempts 5 → `ATTENDANCE_LOCKOUT`.
  - Kejadian berumur 8 hari tidak muncul dengan `days=7`. `days=31` → 400. Mahasiswa → 403.
- [ ] **Step 3:** `npm test -- activity security-alerts` → FAIL.
- [ ] **Step 4:** Implementasi sesuai Interfaces.
- [ ] **Step 5:** `npm test` → semua PASS.
- [ ] **Step 6: Commit (oleh pengguna):** `feat: log aktivitas pribadi dan peringatan keamanan admin`

### Task 4: Flutter profil saya dan profil orang lain

**Files:**
- Create: `mobile_app/lib/services/profile_service.dart`, `mobile_app/lib/features/profile/profile_about_section.dart`, `mobile_app/lib/features/profile/profile_edit_sheet.dart`, `mobile_app/lib/features/profile/user_profile_screen.dart`
- Modify: `features/student/profile_screen.dart`, `features/lecturer/lecturer_profile_screen.dart`, profil admin (`admin_home_screen.dart` bila profil admin ada di sana), model user di AuthProvider (field baru), route `go_router` `/users/:id`, titik masuk (nama dosen di `student/course_detail_screen.dart`, daftar mahasiswa di `lecturer/advisee_screen.dart` dan daftar anggota kelas dosen, `admin/user_list_screen.dart` tidak perlu karena admin punya detail sendiri)
- Test: `mobile_app/test/profile_test.dart`

**Interfaces:**
- Consumes: endpoint Task 2.
- Produces:
  - `ProfileService(ApiClient)` dengan method `updateMyProfile({String? bio, String? email, String? phone}) → Future<Map<String,dynamic>>`, `getUserProfile(String id) → Future<UserProfile>`, `myActivity({String? cursor}) → Future<ActivityPage>` (dipakai Task 5).
  - `UserProfile.displayName`: `"${prefix} ${fullName}, ${suffix}"`, tanpa bagian kosong.
  - `formatPhone('6281234567890')` → `'+62 812-3456-7890'` di `formatters.dart`.
  - Layar menerima `ProfileService?` opsional (injeksi) agar test tidak memakai jaringan.

- [ ] **Step 1: Failing widget tests:**
  - `ProfileAboutSection` menampilkan bio/email/WA dan teks "Gelar dan jenis kelamin diubah oleh admin".
  - Sheet edit: isi email tidak valid → pesan "Format email tidak valid." tanpa memanggil service. Isi valid → fake service menerima nilai dan sheet tertutup.
  - `UserProfileScreen` dengan fake yang mengembalikan email+phone → tombol "Email" dan "WhatsApp" ada. Tanpa kontak → tombol tidak ada dan tampil "Kontak hanya terlihat oleh dosen pengampu/wali.".
  - Test `displayName` dan `formatPhone`.
- [ ] **Step 2:** `flutter test test/profile_test.dart` → FAIL.
- [ ] **Step 3: Implementasi.**
  - Tombol Email memanggil `launchUrl(Uri(scheme:'mailto', path: email))`.
  - Tombol WhatsApp memanggil `launchUrl(Uri.parse('https://wa.me/$phone'), mode: LaunchMode.externalApplication)`. Peluncur di-inject lewat `Future<bool> Function(Uri)` opsional untuk test.
  - Sheet edit adalah StatefulWidget sendiri yang memiliki controllernya.
- [ ] **Step 4:** `flutter analyze && flutter test` → bersih, semua PASS. Test lama yang membuka layar profil diberi fake bila perlu.
- [ ] **Step 5: Commit (oleh pengguna):** `feat: profil diperluas dan profil pengguna lain di aplikasi`

### Task 5: Flutter aktivitas akun dan admin

**Files:**
- Create: `mobile_app/lib/features/profile/activity_screen.dart`, `mobile_app/lib/features/admin/security_alerts_screen.dart`
- Modify: `services/admin_service.dart` (`securityAlerts({int days = 7})`), `admin/student_form_screen.dart` dan `admin/lecturer_form_screen.dart` (isian jenis kelamin, email, WA, gelar untuk dosen), `student_detail_screen.dart`/`lecturer_detail_screen.dart` (tampilkan field baru), menu admin (`admin_manage_screen.dart` atau `admin_home_screen.dart`: "Peringatan keamanan"), tiga layar profil (menu "Aktivitas akun"), route baru
- Test: `mobile_app/test/activity_alerts_test.dart`

**Interfaces:**
- Consumes: `ProfileService.myActivity` (Task 4), endpoint Task 3.
- Produces: `ActivityScreen({ProfileService? service})` dan `SecurityAlertsScreen({AdminService? service})`.

- [ ] **Step 1: Failing widget tests:**
  - `ActivityScreen` dengan fake 2 halaman: menampilkan label, tombol "Muat lagi" memuat halaman 2, lalu tombol hilang. Item "Login berhasil" menampilkan IP. Ada teks "Bukan Anda? Segera ganti password." di header.
  - `SecurityAlertsScreen`: kartu menampilkan label, nama/identifier atau IP, dan "5 kali". Memilih chip "30 hari" memanggil fake dengan `days: 30`. Daftar kosong → "Tidak ada peringatan.".
  - Form dosen admin: mengisi gelar lalu simpan → fake menerima `academicTitleSuffix`.
- [ ] **Step 2:** `flutter test test/activity_alerts_test.dart` → FAIL.
- [ ] **Step 3:** Implementasi. Tanpa `LinearProgressIndicator` animasi di test path (gunakan teks "Memuat…").
- [ ] **Step 4:** `flutter analyze && flutter test` → bersih, semua PASS.
- [ ] **Step 5: Commit (oleh pengguna):** `feat: aktivitas akun dan peringatan keamanan di aplikasi`

### Task 6: Seed, dokumentasi, dan skenario uji

**Files:**
- Modify: `backend-api/db/seeds/demo.sql` (bagian "Fase 4B"), `restore.sh` (hitungan bila ada), `docs/api-documentation.md`, `docs/database-design.md`, `docs/security-design.md`, `docs/progres*.md`, `README.md`

- [ ] **Step 1: Seed.**
  - `UPDATE` gelar + gender semua dosen demo, serta email/WA untuk 3 mahasiswa dan 2 dosen.
  - `INSERT` 6 `LOGIN_FAILED` untuk satu NIM demo dalam 10 menit (`created_at = now() - interval '1 day' + n*interval '1 minute'`), plus 5 dari IP `203.0.113.7` dengan identifier tak dikenal.
  - Idempoten mengikuti pola bagian 4A.
- [ ] **Step 2:** Jalankan seed di `sisdik_test` (bukan `sisdik`) → tanpa error. `npm test` → PASS.
- [ ] **Step 3:** Dokumentasikan endpoint, kolom, aturan `canSeeContact`, allowlist aktivitas, dan definisi peringatan.
- [ ] **Step 4:** Tanya pengguna soal migrate + seed DB `sisdik`. Beri daftar uji coba manual.
- [ ] **Step 5: Commit (oleh pengguna):** `docs: seed, dokumentasi, dan skenario uji fase 4B`
