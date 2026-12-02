# Role Admin / Staf Akademik — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Admin/staf akademik mengelola akun mahasiswa & dosen, prodi, mata kuliah, dosen pengampu, dan MK mahasiswa per semester langsung dari aplikasi Flutter SISDIK.

**Architecture:** Migrasi 7 menambah role `admin`, tabel `admins` dan `study_programs`, serta FK prodi di `students`/`courses`. Backend mendapat modul `src/modules/admin/` di bawah `/api/v1/admin/*` (guard `authenticate + requireRole('admin') + requirePasswordChanged`), dengan service dipecah per domain. Flutter mendapat `features/admin/`, `services/admin_service.dart`, shell admin 3 tab (`Home · Kelola · Profil`), dan pengalihan rute berdasarkan role.

**Tech Stack:** Express 5, PostgreSQL + `pg` (tanpa ORM), `node-pg-migrate` (SQL), `zod`, `argon2`, `jest` + `supertest`; Flutter dengan `provider`, `go_router`, `dio`.

**Spec:** `docs/superpowers/specs/2026-12-02-admin-role-design.md` (dibaca bersama plan ini; nomor § merujuk ke spec).

## Global Constraints

- **Tidak ada `git add`/`git commit` otomatis.** Setiap langkah "Usulkan commit" = tampilkan daftar file + pesan commit ke pengguna; pengguna yang menjalankan.
- **Perintah ke database utama (`sisdik`) dijalankan pengguna** (mis. `npm run migrate:up`). `npm test` memigrasi `sisdik_test` sendiri lewat `tests/setup/global-setup.js`.
- Migrasi baru saja (`7_admin_role.sql`); migrasi 1–6 tidak diedit.
- Query selalu parameterized `$1…`; body/params divalidasi `zod`; error lewat `publicError(status, code, message, details)` dan format `{error: {code, message, details}}`.
- Identitas aktor hanya dari JWT (`req.user.id`); body tambahan diabaikan.
- Komentar kode dan teks UI dalam Bahasa Indonesia.
- Password awal / hasil reset = identifier (NIM/NIP) di-hash Argon2id via `hashPassword` dari `src/utils/password.js`; `must_change_password = true`.
- Format tahun akademik: `YYYY/YYYY Ganjil|Genap`, tahun kedua = tahun pertama + 1.
- Batas nilai: IPK 0.00–4.00, SKS 1–6, semester 1–8, kode prodi ≤ 10 karakter, nama prodi ≤ 100, kode MK ≤ 20, nama MK ≤ 150, nama orang ≤ 150, identifier ≤ 30.
- Flutter: Dio tunggal `ApiClient.dio`, error via `ApiClient.mapError`, widget bersama dari `lib/core/widgets/`, gaya Academic Blue (`AppColors`, `AppText`, `AppSpacing`), light mode, setiap layar punya skeleton/error/empty.
- Seluruh test lama tetap lulus (`npm test` di `backend-api`, `flutter test` di `mobile_app`).

## Review Focus

1. **NIM/NIP/kode bentrok saat edit** → 409 (`IDENTIFIER_TAKEN`, `STUDY_PROGRAM_TAKEN`, `COURSE_CODE_TAKEN`), bukan 500 dari unique violation `23505`. → test di Task 3, 4, 5.
2. **Prodi mahasiswa diganti lalu semester lama disimpan ulang** → MK prodi lama yang masih tercentang lolos, tampil bertanda "Prodi lain", tidak terhapus diam-diam. → test di Task 6.
3. **Token lama akun yang dinonaktifkan/di-reset** → request berikutnya 401 seketika; dosen nonaktif tidak bisa ditambahkan ke MK. → test di Task 4, 5.
4. **ID path bukan UUID / semester path di luar 1–8** → 404 / 400, bukan 500. → test di Task 3, 6.
5. **IPK diketik dengan koma (`3,5`) di HP** → diterima sebagai 3.50; `4,5` ditolak dengan pesan jelas. → test di Task 8.

---

## File Structure

**Backend (`backend-api/`)**
| File | Tanggung jawab |
|---|---|
| `db/migrations/7_admin_role.sql` | Skema §5.1 |
| `src/modules/admin/routes.js` | Semua rute `/admin/*` + guard |
| `src/modules/admin/schema.js` | Skema zod (params & body) |
| `src/modules/admin/controller.js` | Validasi → panggil service → `{data}` |
| `src/modules/admin/helpers.js` | `withTransaction`, `revokeUserCredentials`, `mapUniqueViolation`, `adminAudit` |
| `src/modules/admin/summary.service.js` | Ringkasan + permintaan reset |
| `src/modules/admin/studyPrograms.service.js` | CRUD prodi |
| `src/modules/admin/courses.service.js` | CRUD MK + dosen pengampu |
| `src/modules/admin/accounts.service.js` | Akun mahasiswa/dosen, aktif/nonaktif, reset |
| `src/modules/admin/enrollments.service.js` | MK mahasiswa per semester |
| `src/modules/auth/service.js` | Join `study_programs` & `admins` (kontrak `studyProgram` tetap string) |
| `scripts/create-user.js`, `scripts/import-users.js` | `--role admin`, prodi dicari di tabel |
| `scripts/lib/studyProgramLookup.js` | `findStudyProgramId(client, codeOrName)` untuk CLI |
| Dihapus | `scripts/set-program.js`, `src/utils/studyProgram.js`, `tests/studyProgram.test.js`, script `set-program` di `package.json` |
| `tests/helpers/api-fixtures.js` | Pembuat user + token untuk test HTTP admin |
| `tests/db/migration7.db.test.js`, `tests/db/admin-*.db.test.js` | Test baru |

**Flutter (`mobile_app/lib/`)**
| File | Tanggung jawab |
|---|---|
| `services/admin_service.dart` | Semua panggilan `/admin/*` |
| `core/widgets/app_bottom_nav.dart` | Parameter `destinations` opsional |
| `core/validators.dart` | `parseGpa`, `validateGpa`, `validateRequiredText` |
| `routes/app_router.dart` | Rute `/admin/...` + `roleRedirect` |
| `features/main_shell_screen.dart` | Cabang role `admin` |
| `features/admin/admin_home_screen.dart`, `admin_manage_screen.dart`, `admin_profile_screen.dart` | 3 tab |
| `features/admin/user_list_screen.dart`, `student_form_screen.dart`, `lecturer_form_screen.dart`, `student_detail_screen.dart`, `lecturer_detail_screen.dart`, `reset_requests_screen.dart` | Akun |
| `features/admin/semester_courses_screen.dart` | Atur MK per semester |
| `features/admin/study_program_list_screen.dart`, `study_program_form_screen.dart`, `course_list_screen.dart`, `course_form_screen.dart`, `course_detail_screen.dart` | Akademik |
| `test/admin_*_test.dart` | Test widget/unit |

---

### Task 1: Migrasi 7 + penyesuaian test lama

**Files:**
- Create: `backend-api/db/migrations/7_admin_role.sql`, `backend-api/tests/db/migration7.db.test.js`
- Modify: `backend-api/tests/db/migration6.db.test.js` (hapus 2 test prodi: "prodi sah dan NULL diterima", "prodi di luar daftar ditolak oleh CHECK"; kolom & CHECK itu hilang di migrasi 7), `backend-api/tests/db/security.db.test.js:314-337` (pakai `study_program_id`)

**Interfaces:**
- Produces: tabel `admins(user_id, full_name)`, `study_programs(id, code, name, created_at, updated_at)` berisi `MI`/`TK`/`TRPL`/`TRMG`, kolom `students.study_program_id`, `courses.study_program_id` (FK `ON DELETE RESTRICT`), nilai enum `user_role` `'admin'`. Kolom `students.study_program` tidak ada lagi.

- [ ] **Step 1: Tulis test migrasi yang gagal** — `tests/db/migration7.db.test.js` (pola `openTestTransaction` seperti `migration6.db.test.js`):
  - `study_programs berisi 4 prodi awal`: `SELECT code, name ... ORDER BY code` = `[['MI','Manajemen Informatika'],['TK','Teknik Komputer'],['TRMG','Teknologi Rekayasa Multimedia Grafis'],['TRPL','Teknologi Rekayasa Perangkat Lunak']]`.
  - `users menerima role admin dan tabel admins`: insert user `role='admin'` + baris `admins` berhasil.
  - `kolom teks students.study_program sudah dihapus`: `information_schema.columns` tidak memuat `study_program`, memuat `study_program_id`.
  - `courses.study_program_id boleh NULL (MK Umum)`: insert course tanpa prodi berhasil.
  - `prodi yang dipakai tidak bisa dihapus`: hapus prodi yang direferensikan student → error code `23503`.
- [ ] **Step 2: Jalankan, pastikan gagal** — `cd backend-api && npx jest tests/db/migration7.db.test.js` → FAIL (`relation "study_programs" does not exist`).
- [ ] **Step 3: Tulis `7_admin_role.sql`** persis urutan §5.1 (Up) dan §5.1 butir 6 (Down: buat ulang `study_program VARCHAR(100)`, isi dari join hanya untuk 4 nama asli — lainnya NULL —, pasang ulang `students_study_program_check` dengan 4 nilai migrasi 6, drop `courses.study_program_id`, `students.study_program_id`, `study_programs`, `admins`; komentar bahwa nilai enum `admin` tidak bisa dihapus PostgreSQL). Jangan memakai nilai `'admin'` di baris lain migrasi ini.
- [ ] **Step 4: Sesuaikan `migration6.db.test.js` dan `security.db.test.js:314-337`** — test `security` mengisi prodi lewat `UPDATE students SET study_program_id = (SELECT id FROM study_programs WHERE code = 'TK')` dan tetap mengharapkan `studyProgram === 'Teknik Komputer'`; test "diabaikan" mengecek `study_program_id IS NULL`.
- [ ] **Step 5: Jalankan** — `npx jest tests/db/migration7.db.test.js tests/db/migration6.db.test.js` → PASS. (`security.db.test.js` baru lulus setelah Task 2.)
- [ ] **Step 6: Usulkan commit** — `feat(db): migrasi 7 role admin, tabel prodi, FK prodi mahasiswa & MK`.

### Task 2: Auth & CLI mengikuti skema baru

**Files:**
- Modify: `backend-api/src/modules/auth/service.js` (query di baris ±16–24, ±136–143, ±298–310, ±430–440 dan `buildUser`), `scripts/create-user.js`, `scripts/import-users.js`, `package.json` (hapus script `set-program`), `db/seeds/demo.sql`, `scripts/seed.js` bila memuat prodi
- Create: `backend-api/scripts/lib/studyProgramLookup.js`
- Delete: `scripts/set-program.js`, `src/utils/studyProgram.js`, `tests/studyProgram.test.js`
- Test: `tests/db/security.db.test.js` (yang sudah diubah Task 1), `tests/auth.test.js`, + test baru di `tests/db/admin-auth.db.test.js`

**Interfaces:**
- Consumes: skema Task 1.
- Produces: `buildUser(row)` → mahasiswa `{id, identifier, role, name, mustChangePassword, nim, gpa, studyProgram: string|null}` (nama prodi), dosen `{..., nip}`, admin `{id, identifier, role: 'admin', name, mustChangePassword}`. `findStudyProgramId(client, codeOrName: string) → Promise<string|null>` (cocok persis `code` atau `name`).

- [ ] **Step 1: Test gagal** — `tests/db/admin-auth.db.test.js`: buat user admin (`admins.full_name = 'Admin Uji'`, password diketahui) → `POST /auth/login` 200, `data.user` = `{role: 'admin', name: 'Admin Uji', identifier}` tanpa `nim`/`nip`/`studyProgram`; `GET /me` sama + `hasPhoto`, `faceEnrolled`.
- [ ] **Step 2: Jalankan** — `npx jest tests/db/admin-auth.db.test.js tests/db/security.db.test.js` → FAIL (`column s.study_program does not exist`).
- [ ] **Step 3: Ubah query auth** — tiap query profil: `LEFT JOIN study_programs sp ON sp.id = s.study_program_id`, pilih `sp.name AS study_program`; `LEFT JOIN admins a ON a.user_id = u.id`, pilih `a.full_name AS admin_name`; `buildUser` memilih nama per role.
- [ ] **Step 4: CLI** — `create-user`: role `student|lecturer|admin` (admin → tabel `admins`); `--program` hanya mahasiswa, dicari via `findStudyProgramId`, tidak ketemu → error `Program studi tidak ditemukan: "<nilai>". Gunakan kode atau nama di tabel study_programs.`; `import-users`: kolom `program` sama. Hapus file/scripts di daftar Delete. `demo.sql`: isi `study_program_id` MK demo dan mahasiswa demo via subquery kode, tambah admin demo (identifier `admin01`, nama `Admin Akademik`) dengan password dari pola seed yang ada.
- [ ] **Step 5: Jalankan seluruh test backend** — `npm test` → PASS semua (termasuk `security.db.test.js`).
- [ ] **Step 6: Usulkan commit** — `feat(auth): profil membaca prodi dari tabel, dukung role admin; CLI admin`.

### Task 3: Modul admin — kerangka, ringkasan, CRUD prodi

**Files:**
- Create: `src/modules/admin/{routes,schema,controller,helpers,summary.service,studyPrograms.service}.js`, `tests/helpers/api-fixtures.js`, `tests/db/admin-study-programs.db.test.js`
- Modify: `src/app.js` (daftarkan `adminRoutes` setelah `lecturerRoutes`)

**Interfaces:**
- Produces (`helpers.js`):
  - `withTransaction(fn: (client) => Promise<T>) → Promise<T>` — `pool.connect()`, `BEGIN/COMMIT/ROLLBACK`, `release()` (pola yang sama dengan auth service).
  - `mapUniqueViolation(error, code: string, message: string)` — `error.code === '23505'` → lempar `publicError(409, code, message)`; selain itu lempar ulang.
  - `revokeUserCredentials(client, userId) → Promise<void>` — set `revoked_at = now()` pada `sessions`, `biometric_credentials`, `face_credentials` yang masih aktif.
  - `adminAudit(client, {adminId, action, entityType, entityId, ipAddress, metadata})` — insert ke `audit_logs` memakai `client` (dalam transaksi).
- Produces (`tests/helpers/api-fixtures.js`): `createUser(db, {identifier, role, fullName, password?, gpa?, studyProgramCode?, mustChangePassword?}) → id`, `tokenFor(app, identifier, password?) → token`, `auth(token) → header`.
- Produces API: `GET /admin/summary` → `{students, lecturers, studyPrograms, courses, pendingResetRequests}` (angka; `students`/`lecturers` hanya akun aktif). `GET /admin/study-programs` → `[{id, code, name, studentCount, courseCount}]` urut `code`. `POST` `{code, name}` → 201 objek prodi. `PUT /admin/study-programs/:id` `{code, name}`. `DELETE` → `{data: null}`.

- [ ] **Step 1: Test gagal** — `admin-study-programs.db.test.js`:
  - RBAC: tanpa token → 401; token mahasiswa & dosen → 403 `FORBIDDEN` untuk `GET /admin/summary`; admin dengan `must_change_password = true` → 403 `PASSWORD_CHANGE_REQUIRED`.
  - `GET /admin/summary` admin → 200, angka sesuai data uji (hitung selisih sebelum/sesudah membuat 1 mahasiswa).
  - CRUD: buat `{code:'TI', name:'Teknik Informatika'}` 201; kode/nama duplikat → 409 `STUDY_PROGRAM_TAKEN`; `code` kosong → 400 `VALIDATION_ERROR`; ubah nama 200; hapus prodi yang dipakai mahasiswa → 409 `STUDY_PROGRAM_IN_USE`; hapus prodi kosong → 200 dan hilang dari daftar.
  - `PUT /admin/study-programs/bukan-uuid` → 404; UUID acak → 404 `NOT_FOUND`.
  - Audit: setelah buat prodi ada `audit_logs` `action = 'ADMIN_STUDY_PROGRAM_CREATED'`, `user_id = admin`, `entity_id = id prodi`.
- [ ] **Step 2: Jalankan** — `npx jest tests/db/admin-study-programs.db.test.js` → FAIL (404 rute).
- [ ] **Step 3: Implementasi** — `routes.js` dengan `adminGuard = [authenticate, requireRole('admin'), requirePasswordChanged]`; `controller.js` memakai fungsi `validate(schema, value)` yang sama dengan `lecturers/controller.js` (pindahkan salinannya ke `admin/schema.js` sebagai ekspor `validate`); param ID bukan UUID → lempar `publicError(404, 'NOT_FOUND', 'Data tidak ditemukan.')` (bukan 400, §5.3). `code` di-trim dan di-uppercase.
- [ ] **Step 4: Jalankan** → PASS; `npm test` → PASS semua.
- [ ] **Step 5: Usulkan commit** — `feat(admin): kerangka modul admin, ringkasan, CRUD program studi`.

### Task 4: Mata kuliah + dosen pengampu

**Files:**
- Create: `src/modules/admin/courses.service.js`, `tests/db/admin-courses.db.test.js`
- Modify: `src/modules/admin/{routes,schema,controller}.js`

**Interfaces:**
- Consumes: `helpers.js` (Task 3), `api-fixtures.js`.
- Produces API:
  - `GET /admin/courses?semester=&studyProgramId=` → `[{id, code, name, credits, semester, studyProgram: {id, code, name}|null, lecturerCount, studentCount}]` urut `semester, code`.
  - `POST /admin/courses` `{code, name, credits, semester, studyProgramId: uuid|null}` → 201.
  - `GET /admin/courses/:id` → objek di atas + `lecturers: [{id, name, nip, isActive}]` + `locked: boolean` (true bila punya mahasiswa atau tugas).
  - `PUT /admin/courses/:id` (body sama dengan POST), `DELETE /admin/courses/:id`.
  - `POST /admin/courses/:id/lecturers` `{lecturerId}` → 201; `DELETE /admin/courses/:id/lecturers/:lecturerId` → 200.

- [ ] **Step 1: Test gagal** — `admin-courses.db.test.js`:
  - Buat MK prodi TRPL dan MK Umum (`studyProgramId: null`) → 201; kode duplikat → 409 `COURSE_CODE_TAKEN`; `credits: 7` / `semester: 9` → 400; `studyProgramId` UUID tak dikenal → 400 `VALIDATION_ERROR`.
  - Filter `?semester=3&studyProgramId=<TRPL>` hanya mengembalikan MK TRPL semester 3 (MK Umum tidak ikut filter prodi).
  - Kunci: MK yang sudah ada di `student_courses` → `PUT` mengubah `semester` atau `studyProgramId` → 409 `COURSE_IN_USE`; mengubah `name`/`credits` saja → 200.
  - Hapus: MK punya `assignments` → 409 `COURSE_HAS_ASSIGNMENTS`; MK tanpa tugas tetapi berelasi → 200 dan baris `student_courses`/`lecturer_courses` ikut hilang.
  - Dosen: tambah dosen aktif → 201, muncul di `GET` detail; tambah dua kali → 409 `LECTURER_ALREADY_ASSIGNED`; tambah dosen nonaktif → 400 `LECTURER_INACTIVE`; `lecturerId` milik mahasiswa → 404; lepas dosen yang punya tugas di MK → 409 `LECTURER_HAS_ASSIGNMENTS`; lepas dosen tanpa tugas → 200.
  - Audit `ADMIN_COURSE_CREATED`, `ADMIN_LECTURER_ASSIGNED`, `ADMIN_LECTURER_UNASSIGNED` tercatat.
- [ ] **Step 2: Jalankan** — `npx jest tests/db/admin-courses.db.test.js` → FAIL.
- [ ] **Step 3: Implementasi** `courses.service.js` — `listCourses(filter)`, `getCourse(id)`, `createCourse(adminId, body, ip)`, `updateCourse(adminId, id, body, ip)`, `deleteCourse(adminId, id, ip)`, `assignLecturer(adminId, courseId, lecturerId, ip)`, `unassignLecturer(adminId, courseId, lecturerId, ip)`. Pemeriksaan kunci/tugas dan perubahan dalam satu `withTransaction` dengan `SELECT ... FOR UPDATE` pada baris course.
- [ ] **Step 4: Jalankan** → PASS; `npm test` → PASS.
- [ ] **Step 5: Usulkan commit** — `feat(admin): CRUD mata kuliah dan dosen pengampu`.

### Task 5: Akun mahasiswa & dosen

**Files:**
- Create: `src/modules/admin/accounts.service.js`, `tests/db/admin-accounts.db.test.js`
- Modify: `src/modules/admin/{routes,schema,controller,summary.service}.js`

**Interfaces:**
- Consumes: `helpers.js`, `hashPassword`.
- Produces API (§5.3):
  - `GET /admin/students?q=` → `[{id, name, nim, studyProgram: {id, code, name}|null, gpa: number, isActive}]`, urut `name`, maks 200; `q` = `ILIKE` nama atau NIM.
  - `POST /admin/students` `{fullName, nim, studyProgramId, gpa?}` → 201 `{id, ...}`.
  - `GET /admin/students/:id` → `{id, name, nim, studyProgram, gpa, isActive, mustChangePassword, semesters: [{semester, academicTerm, courseCount, credits, courses: [{id, code, name, credits}]}]}` urut semester.
  - `PUT /admin/students/:id` `{fullName?, nim?, studyProgramId?, gpa?}` (minimal satu field).
  - `GET /admin/lecturers?q=` → `[{id, name, nip, isActive, courseCount}]`; `POST /admin/lecturers` `{fullName, nip}`; `GET /admin/lecturers/:id` → `+ courses: [{id, code, name, semester}]`; `PUT /admin/lecturers/:id` `{fullName?, nip?}`.
  - `POST /admin/users/:id/deactivate|activate|reset-password` → `{data: {id, isActive}}` / `{data: null}`.
  - `GET /admin/password-reset-requests` → `[{id, userId, name, identifier, role, requestedAt}]` hanya `pending`, bukan admin, urut `requested_at`.

- [ ] **Step 1: Test gagal** — `admin-accounts.db.test.js`:
  - Buat mahasiswa `{fullName:'Budi', nim:'T…01', studyProgramId: TRPL}` → 201; login dengan password = NIM → 200 dan `mustChangePassword: true`; `gpa` default 0. Tanpa `studyProgramId` → 400. NIM sudah dipakai (oleh mahasiswa ATAU dosen) → 409 `IDENTIFIER_TAKEN`. `gpa: 4.01` → 400.
  - Edit NIM ke NIM yang sudah ada → 409 `IDENTIFIER_TAKEN`; edit NIM valid → 200, login dengan NIM baru + password lama berhasil; edit `gpa: 3.5` → `GET` detail `gpa === 3.5`.
  - Buat dosen → 201, login dengan NIP → 200.
  - Nonaktifkan: token mahasiswa yang didapat sebelumnya → `GET /me` 401; login → 401 `INVALID_CREDENTIALS`; baris `biometric_credentials`/`face_credentials` aktif ikut ter-`revoked_at`; daftar mahasiswa memuat `isActive: false`. Aktifkan → login berhasil lagi; face credential tetap tercabut.
  - Reset password: setelah mahasiswa mengganti password, reset → login password = NIM berhasil + `mustChangePassword: true`; token lama 401; `password_histories.change_type = 'admin_reset'`; permintaan reset `pending` milik akun itu jadi `done` dengan `handled_at` terisi.
  - `POST /admin/users/<id admin>/deactivate` → 404; `GET /admin/students/<id dosen>` → 404.
  - `GET /admin/password-reset-requests` memuat permintaan dari `POST /auth/forgot-password` mahasiswa; `summary.pendingResetRequests` ikut bertambah.
  - `?q=` mencari sebagian nama (huruf besar/kecil diabaikan) dan sebagian NIM.
  - Integrity: `role`, `password`, `isActive` di body `POST`/`PUT` diabaikan (akun tetap student, aktif, password = NIM).
  - Audit `ADMIN_USER_CREATED`, `ADMIN_USER_UPDATED` (metadata berisi nama field yang berubah, tanpa nilai password/hash), `ADMIN_USER_DEACTIVATED`, `ADMIN_USER_ACTIVATED`, `ADMIN_PASSWORD_RESET`.
- [ ] **Step 2: Jalankan** — `npx jest tests/db/admin-accounts.db.test.js` → FAIL.
- [ ] **Step 3: Implementasi `accounts.service.js`** — `listStudents(q)`, `createStudent`, `getStudent`, `updateStudent`, `listLecturers(q)`, `createLecturer`, `getLecturer`, `updateLecturer`, `setActive(adminId, userId, isActive, ip)`, `resetPassword(adminId, userId, ip)`, `listResetRequests()` di `summary.service.js`. Semua tulis dalam `withTransaction`; target dicari dengan `role IN ('student','lecturer')` (dan role sesuai endpoint), selain itu 404. Pemetaan `23505` pada `users.identifier` → `IDENTIFIER_TAKEN`.
- [ ] **Step 4: Jalankan** → PASS; `npm test` → PASS.
- [ ] **Step 5: Usulkan commit** — `feat(admin): kelola akun mahasiswa/dosen, nonaktif, reset password`.

### Task 6: MK mahasiswa per semester

**Files:**
- Create: `src/modules/admin/enrollments.service.js`, `tests/db/admin-enrollments.db.test.js`
- Modify: `src/modules/admin/{routes,schema,controller}.js`

**Interfaces:**
- Consumes: `helpers.js`, data Task 4–5.
- Produces API:
  - `GET /admin/students/:id/semesters/:semester/course-options` → `{semester, academicTerm: string|null, configured: boolean, options: [{id, code, name, credits, isGeneral: boolean, otherProgram: boolean, selected: boolean, locked: boolean}]}` urut `isGeneral, code`. `configured=false` → semua `selected=true`. `locked` = mahasiswa punya pengumpulan di tugas MK itu.
  - `PUT /admin/students/:id/semesters/:semester/courses` `{academicTerm, courseIds: uuid[]}` → isi semester terbaru (bentuk sama dengan satu elemen `semesters` di Task 5).
- Schema: `semester` param = integer 1–8 (bukan → 400 `VALIDATION_ERROR`); `academicTerm` regex `^(\d{4})\/(\d{4}) (Ganjil|Genap)$` + refine tahun kedua = pertama + 1; `courseIds` unik, maks 30.

- [ ] **Step 1: Test gagal** — `admin-enrollments.db.test.js` (mahasiswa prodi TRPL; MK: TRPL-s3 A & B, TK-s3 C, Umum-s3 D, TRPL-s4 E):
  - Options semester 3 belum diatur → A, B, D, semua `selected`, `configured:false`, C tidak muncul.
  - `PUT {academicTerm:'2026/2027 Ganjil', courseIds:[A, D]}` → 200, detail mahasiswa semester 3 = 2 MK, SKS dijumlah; options → A, D `selected`, B tidak.
  - Validasi: `courseIds:[C]` (prodi lain, belum diambil) → 400 `INVALID_COURSE_SELECTION`; `[E]` (semester 4) → 400 `INVALID_COURSE_SELECTION`; `academicTerm:'2026/2028 Ganjil'` → 400; `/semesters/9/...` dan `/semesters/x/...` → 400; mahasiswa tanpa prodi → 400 `STUDENT_NO_PROGRAM`.
  - **Pengumpulan:** buat tugas di A + pengumpulan mahasiswa → options A `locked:true`; `PUT {courseIds:[D]}` → 409 `COURSE_HAS_SUBMISSIONS`, pesan memuat kode A, isi semester tidak berubah.
  - **Ganti prodi (Review Focus 2):** ubah prodi mahasiswa ke TK → options semester 3 memuat A `otherProgram:true, selected:true` + C; `PUT {courseIds:[A, C, D]}` → 200.
  - Mengosongkan semester (`courseIds: []`) tanpa pengumpulan → 200, semester hilang dari detail.
  - Audit `ADMIN_STUDENT_COURSES_SET` dengan metadata `{semester, academicTerm, added:[kode], removed:[kode]}`.
- [ ] **Step 2: Jalankan** — `npx jest tests/db/admin-enrollments.db.test.js` → FAIL.
- [ ] **Step 3: Implementasi** — `getCourseOptions(studentId, semester)`, `setSemesterCourses(adminId, studentId, semester, body, ip)`. Algoritme simpan (satu transaksi, `SELECT ... FOR UPDATE` baris student):
  1. `current` = MK mahasiswa dengan `courses.semester = N`.
  2. Setiap `courseId` harus `courses.semester = N` dan (prodi = prodi mahasiswa ATAU NULL ATAU ada di `current`), selain itu 400.
  3. `removed = current − courseIds`; bila ada `removed` yang punya `assignment_submissions` milik mahasiswa → 409 dengan kode-kode MK itu.
  4. Hapus `removed`; `INSERT ... ON CONFLICT (student_id, course_id) DO UPDATE SET academic_term` untuk `courseIds`.
- [ ] **Step 4: Jalankan** → PASS; `npm test` → PASS.
- [ ] **Step 5: Usulkan commit** — `feat(admin): atur mata kuliah mahasiswa per semester`.

### Task 7: Dokumen backend

**Files:** Modify `docs/api-documentation.md` (bagian "Admin" dengan tabel §5.3 + kode error dari Task 3–6), `docs/database-design.md` (migrasi 7), `docs/security-design.md` (baris RBAC admin + test baru), `docs/requirements.md` (baris 22, 178, 625–626: admin kini di aplikasi), `docs/context.md` (§1, §3 scripts, §5 kolom Admin), `.github/copilot-instructions.md` (bila menyebut tanpa admin/`set-program`), `README.md` (cara membuat admin pertama: `npm run create-user -- --role admin --identifier admin01 --name "Admin Akademik" --password <sementara>`).

- [ ] **Step 1: Perbarui dokumen di atas.** Tidak ada lagi rujukan ke `set-program` atau "tidak ada dashboard admin": `grep -rn "set-program\|dashboard admin" docs README.md .github` → hanya rujukan historis di `docs/phases/` & spec lama.
- [ ] **Step 2: Usulkan commit** — `docs: role admin di API, database, keamanan, dan requirements`.

### Task 8: Flutter — service, validator, navigasi, shell admin

**Files:**
- Create: `lib/services/admin_service.dart`, `lib/features/admin/{admin_home_screen,admin_manage_screen,admin_profile_screen}.dart`, `test/admin_shell_test.dart`
- Modify: `lib/core/widgets/app_bottom_nav.dart`, `lib/core/validators.dart`, `lib/features/main_shell_screen.dart`, `lib/routes/app_router.dart`, `test/validators_formatters_test.dart`

**Interfaces:**
- Produces `AdminService` (semua return `response.data['data']` ter-cast; `Map<String, dynamic>` / `List<dynamic>`), satu metode per endpoint §5.3: `getSummary()`, `getResetRequests()`, `getStudyPrograms()`, `createStudyProgram(code, name)`, `updateStudyProgram(id, code, name)`, `deleteStudyProgram(id)`, `getCourses({int? semester, String? studyProgramId})`, `getCourse(id)`, `createCourse(Map body)`, `updateCourse(id, Map body)`, `deleteCourse(id)`, `assignLecturer(courseId, lecturerId)`, `unassignLecturer(courseId, lecturerId)`, `getStudents({String? q})`, `getStudent(id)`, `createStudent(Map body)`, `updateStudent(id, Map body)`, `getLecturers({String? q})`, `getLecturer(id)`, `createLecturer(Map body)`, `updateLecturer(id, Map body)`, `setActive(userId, bool active)`, `resetPassword(userId)`, `getCourseOptions(studentId, int semester)`, `setSemesterCourses(studentId, int semester, String academicTerm, List<String> courseIds)`.
- Produces validator: `double? parseGpa(String input)` (trim, koma → titik, `null` bila bukan angka), `String? validateGpa(String input)` (`null` bila 0–4, selain itu `'IPK harus angka 0.00–4.00.'`), `String? validateRequiredText(String input, String label)` (`'$label wajib diisi.'`).
- Produces `AppBottomNav({required currentIndex, required onTap, List<NavigationDestination>? destinations})` — default = 3 tab lama.
- Produces `String? roleRedirect(String location, String? role)`: role `admin` + lokasi diawali `/courses/`, `/assignments/`, `/lecturer/` → `/home`; role bukan admin + lokasi diawali `/admin/` → `/home`; selain itu `null`. Dipanggil di cabang `authenticated` setelah `authenticatedRedirect`.

- [ ] **Step 1: Test gagal**
  - `validators_formatters_test.dart`: `parseGpa('3,5') == 3.5`, `parseGpa(' 4 ') == 4.0`, `parseGpa('abc') == null`; `validateGpa('4,5') == 'IPK harus angka 0.00–4.00.'`, `validateGpa('3,50') == null`; `validateRequiredText(' ', 'Nama') == 'Nama wajib diisi.'`.
  - `admin_shell_test.dart`: `roleRedirect('/admin/students', 'student') == '/home'`; `roleRedirect('/courses/c1', 'admin') == '/home'`; `roleRedirect('/admin/students', 'admin') == null`. `MainShellScreen` dengan user `role: 'admin'` (pola `ChangeNotifierProvider` seperti `lecturer_screens_test.dart`, `AdminHomeScreen`/`AdminManageScreen` menerima `AdminService? service` palsu) menampilkan label nav `Home`, `Kelola`, `Profil`. `AdminHomeScreen` dengan ringkasan `{students: 124, lecturers: 18, studyPrograms: 4, courses: 36, pendingResetRequests: 2}` menampilkan `124`, `Mahasiswa`, `Tambah mahasiswa`, `Tambah dosen`, `Permintaan reset password`, `2 menunggu`. `AdminManageScreen` menampilkan 4 kotak `Mahasiswa`, `Dosen`, `Prodi`, `Mata Kuliah`.
- [ ] **Step 2: Jalankan** — `cd mobile_app && flutter test test/validators_formatters_test.dart test/admin_shell_test.dart` → FAIL.
- [ ] **Step 3: Implementasi** — layar sesuai §5.4 & mockup (`Home`: sapaan + `ProfileAvatar`, grid 4 `InfoTile`/kartu angka, aksi cepat; `Kelola`: grid 2×2 kartu dengan ikon `school_rounded`, `person_rounded`, `account_balance_rounded`, `menu_book_rounded` + jumlah; `Profil`: seperti `LecturerProfileScreen` dengan label identifier `ID Admin` dan tanpa daftar MK). Nav admin: `home_rounded`/`Home`, `dashboard_rounded`/`Kelola`, `person_rounded`/`Profil`. Tambahkan semua rute `/admin/...` yang dipakai Task 9–11 sebagai `GoRoute` dengan `fadeSlidePage` (layar yang belum ada boleh menyusul di task masing-masing; daftarkan rute bersama layarnya).
- [ ] **Step 4: Jalankan** → PASS; `flutter test` → PASS semua; `flutter analyze` → tanpa error baru.
- [ ] **Step 5: Usulkan commit** — `feat(app): shell admin, AdminService, validator IPK, pengalihan rute per role`.

### Task 9: Flutter — layar akun

**Files:**
- Create: `lib/features/admin/{user_list_screen,student_form_screen,lecturer_form_screen,student_detail_screen,lecturer_detail_screen,reset_requests_screen}.dart`, `test/admin_accounts_test.dart`
- Modify: `lib/routes/app_router.dart`

**Interfaces:**
- Consumes: `AdminService`, validator Task 8.
- Rute: `/admin/students`, `/admin/students/new`, `/admin/students/:id`, `/admin/students/:id/edit`, `/admin/lecturers`, `/admin/lecturers/new`, `/admin/lecturers/:id`, `/admin/lecturers/:id/edit`, `/admin/reset-requests`. `UserListScreen({required String role, AdminService? service})` dengan `role` `'student' | 'lecturer'`.

- [ ] **Step 1: Test gagal** — `admin_accounts_test.dart` (service palsu):
  - Daftar mahasiswa menampilkan `Budi Santoso` dan `2301001 · TRPL · IPK 3.50`; akun nonaktif menampilkan `Nonaktif`; mengetik di kolom cari memanggil `getStudents(q: 'bud')` (setelah debounce 300 ms).
  - Form mahasiswa: simpan kosong menampilkan `Nama wajib diisi.`, `NIM wajib diisi.`, `Program studi wajib dipilih.`; IPK `4,5` → `IPK harus angka 0.00–4.00.`; isi valid memanggil `createStudent` dengan `gpa: 3.5` lalu menampilkan `Akun dibuat. Password awal = NIM.`. Error 409 dari service → pesan `ApiClient.mapError` tampil di form.
  - Detail mahasiswa: menampilkan kartu `Semester 1`, `2025/2026 Ganjil`, `7 MK · 20 SKS`, tombol `Atur semester`, `Edit data`, `Reset password`, `Nonaktifkan akun`; menekan `Reset password` membuka `ConfirmDialog`, konfirmasi memanggil `resetPassword` dan menampilkan `Password direset ke NIM.`. Akun nonaktif menampilkan `Aktifkan akun`.
  - Daftar permintaan reset menampilkan nama + identifier; kosong → `Tidak ada permintaan reset password.`.
- [ ] **Step 2: Jalankan** — `flutter test test/admin_accounts_test.dart` → FAIL.
- [ ] **Step 3: Implementasi** layar sesuai mockup 1, 3 (§5.4). Form dosen: nama + NIP, pesan sukses `Akun dibuat. Password awal = NIP.`. Dropdown prodi dari `getStudyPrograms()`.
- [ ] **Step 4: Jalankan** → PASS; `flutter test` → PASS.
- [ ] **Step 5: Usulkan commit** — `feat(app): layar admin kelola akun mahasiswa dan dosen`.

### Task 10: Flutter — Atur Mata Kuliah per semester

**Files:**
- Create: `lib/features/admin/semester_courses_screen.dart`, `test/admin_semester_courses_test.dart`
- Modify: `lib/routes/app_router.dart` (`/admin/students/:id/semesters/:semester`)

**Interfaces:**
- Consumes: `AdminService.getCourseOptions`, `setSemesterCourses`.
- Produces: `List<String> academicTermChoices(DateTime now, String? saved)` (top-level di file layar): Ganjil & Genap untuk tahun akademik berjalan −1, berjalan, +1 (tahun akademik berjalan dimulai Agustus), ditambah `saved` bila tidak ada; urut naik.

- [ ] **Step 1: Test gagal**
  - `academicTermChoices(DateTime(2026, 12, 2), null)` = `['2025/2026 Ganjil','2025/2026 Genap','2026/2027 Ganjil','2026/2027 Genap','2027/2028 Ganjil','2027/2028 Genap']`; dengan `saved: '2020/2021 Genap'` memuat nilai itu di urutan pertama.
  - Layar: chip `1`–`8`, opsi bertanda `Umum` dan `Prodi lain`; MK `locked` tercentang dengan ikon kunci dan tidak bisa dihapus centangnya; tombol `Simpan (3 MK · 8 SKS)` diperbarui saat centang berubah; ganti chip semester memuat opsi semester itu; simpan memanggil `setSemesterCourses(id, 3, '2026/2027 Ganjil', [...])`; error 409 menampilkan pesan dari server.
- [ ] **Step 2: Jalankan** — `flutter test test/admin_semester_courses_test.dart` → FAIL.
- [ ] **Step 3: Implementasi** sesuai mockup 4.
- [ ] **Step 4: Jalankan** → PASS; `flutter test` → PASS.
- [ ] **Step 5: Usulkan commit** — `feat(app): atur mata kuliah mahasiswa per semester`.

### Task 11: Flutter — Prodi & Mata Kuliah

**Files:**
- Create: `lib/features/admin/{study_program_list_screen,study_program_form_screen,course_list_screen,course_form_screen,course_detail_screen}.dart`, `test/admin_academic_test.dart`
- Modify: `lib/routes/app_router.dart` (`/admin/study-programs`, `/admin/study-programs/new`, `/admin/study-programs/:id/edit`, `/admin/courses`, `/admin/courses/new`, `/admin/courses/:id`, `/admin/courses/:id/edit`)

**Interfaces:**
- Consumes: `AdminService`.

- [ ] **Step 1: Test gagal** — `admin_academic_test.dart`:
  - Daftar prodi: `TRPL` + `Teknologi Rekayasa Perangkat Lunak` + `12 mahasiswa · 9 MK`; hapus → `ConfirmDialog`; 409 → pesan server tampil.
  - Form MK: dropdown prodi memuat `Umum (semua prodi)` sebagai pilihan pertama dan mengirim `studyProgramId: null`; SKS 1–6 dan semester 1–8 berupa dropdown; detail MK dengan `locked: true` → form edit menonaktifkan field semester & prodi dan menampilkan `Semester dan prodi terkunci karena MK sudah dipakai.`.
  - Detail MK: daftar dosen pengampu, `＋ Tambah` membuka bottom sheet berisi hanya dosen aktif yang belum mengampu; ✕ memanggil `unassignLecturer`; 409 → pesan server tampil.
  - Daftar MK: filter chip semester & dropdown prodi memanggil `getCourses(semester: 3, studyProgramId: 'p1')`.
- [ ] **Step 2: Jalankan** — `flutter test test/admin_academic_test.dart` → FAIL.
- [ ] **Step 3: Implementasi** sesuai mockup 5, 6.
- [ ] **Step 4: Jalankan** → PASS; `flutter test` → PASS; `flutter analyze` bersih.
- [ ] **Step 5: Usulkan commit** — `feat(app): layar admin program studi dan mata kuliah`.

### Task 12: Dokumen UI + verifikasi akhir

**Files:** Modify `docs/ui-screens.md` (bagian Admin: layar Task 8–11 + teks fungsional), `docs/progres.md` (entri fitur admin), `README.md` (skenario demo admin: login admin → buat prodi → buat MK → buat mahasiswa → atur MK semester → login mahasiswa dengan NIM → wajib ganti password → MK tampil).

- [ ] **Step 1: Perbarui dokumen.**
- [ ] **Step 2: Verifikasi** — `cd backend-api && npm test` → semua PASS; `cd mobile_app && flutter test && flutter analyze` → PASS, tanpa error.
- [ ] **Step 3: Minta pengguna menjalankan** `cd backend-api && npm run migrate:up` (database `sisdik`) lalu `npm run create-user -- --role admin ...`, dan mencoba skenario demo di HP. Laporkan hasil apa adanya.
- [ ] **Step 4: Usulkan commit** — `docs: layar admin dan skenario demo`.
