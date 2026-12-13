# Fase 1A — Struktur Akademik & Admin Bercakupan Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Jurusan → Prodi → Rombel, periode akademik, semester otomatis, admin jurusan/prodi bercakupan, jabatan dosen, dosen wali, import mahasiswa CSV, dan penghapusan input IPK oleh admin.

**Architecture:** Satu migrasi SQL baru (`8_academic_structure.sql`) menambah tabel/kolom. Role tetap `admin`; middleware `loadAdminScope` memasang `req.adminScope`, dan setiap service admin menerima scope lalu menyaring prodi (di luar cakupan → 404, aksi khusus jurusan → 403). Semester dihitung oleh satu fungsi murni. Aplikasi Flutter menampilkan menu admin sesuai cakupan dari `/me`.

**Tech Stack:** Node/Express 5, zod 4, pg, node-pg-migrate (SQL), multer, jest + supertest (DB uji `sisdik_test` dengan rollback); Flutter + Provider + Dio.

**Spec:** `docs/superpowers/specs/2026-12-13-fase-1-struktur-akademik-design.md` (bagian 1A, §8). Kelas (`classes`, `class_lecturers`, `class_members`) dan pemindahan tugas **bukan** bagian rencana ini (Fase 1B).

## Global Constraints
- **Jangan `git add`/`git commit`.** Langkah "Commit" diganti "Checkpoint: jalankan test, laporkan ke pengguna"; pengguna commit sendiri.
- Migrasi SQL dengan bagian `-- Up Migration` / `-- Down Migration`, bisa jalan di database kosong (global-setup `npm test` menjalankan semua migrasi).
- Data demo lama **tidak** dikonversi (keputusan "mulai bersih"); migrasi hanya harus valid untuk data yang ada di database uji.
- Pola respons: `{ data }` / `{ error: { code, message, details } }` lewat `publicError`. Data di luar cakupan → 404 `NOT_FOUND` + audit `ACCESS_DENIED`; aksi khusus jurusan oleh admin prodi → 403 `FORBIDDEN`.
- Audit admin lewat `adminAudit(client, …)` di `src/modules/admin/helpers.js`; tanpa password/daftar NIM massal di metadata.
- Password awal akun baru/import = NIM/NIP, `must_change_password = true`, hash lewat `hashPassword` (`src/utils/password.js`).
- Prodi final: `MI` D3 Manajemen Informatika (6 smt), `TK` D3 Teknik Komputer (6), `TRPL` D4 Teknologi Rekayasa Perangkat Lunak (8), `TMG` D4 Teknologi Multimedia Grafis (8). Jurusan: `KI` Teknik Komputer dan Informatika.
- Semester: `(start_year − cohort_year) × 2 + (term = 'ganjil' ? 1 : 2) + semester_adjustment`.
- Admin tidak bisa mengisi IPK; `gpa` di body diabaikan (bukan error), `students.gpa` tetap ada & read-only.
- `student_courses`/`lecturer_courses` dan layar "MK per semester" **tetap berjalan** di 1A (dihapus di 1B) agar aplikasi tetap utuh di antara dua fase. *(Keputusan perencana.)*
- UI Flutter mengikuti `docs/DESIGN_SYSTEM.md` dan widget di `mobile_app/lib/core/widgets/`.

## Review Focus
1. **Admin prodi menebak ID prodi lain** di setiap rute `/admin/*` yang menerima `:id` atau `studyProgramId` di body/query (mahasiswa, MK, rombel, users activate/reset, import) → selalu 404 / 400, tidak pernah data bocor. Test di Task 3 (tabel rute) dan Task 5/7.
2. **Mengaktifkan periode baru** saat periode lain aktif → periode lama otomatis nonaktif dalam satu transaksi, tidak pernah dua aktif / nol aktif karena error di tengah. Test di Task 4.
3. **CSV dengan BOM UTF-8, baris kosong di akhir, CRLF, NIM dobel di file, NIM yang sudah ada** → BOM/CRLF/baris kosong diterima; duplikat → error per baris; tidak ada yang tersimpan. Test di Task 7.
4. **Tidak ada periode aktif** (database baru) → endpoint yang menampilkan semester tetap 200 dengan `semester: null`, bukan 500. Test di Task 2 dan Task 5.
5. **Mengakhiri/menunjuk jabatan** saat jabatan yang sama di cakupan yang sama masih terisi → 409 `POSITION_OCCUPIED`, tidak ada dua Kaprodi aktif. Test di Task 6.

---

### Task 1: Migrasi struktur akademik + fixture uji

**Files:**
- Create: `backend-api/db/migrations/8_academic_structure.sql`
- Modify: `backend-api/tests/helpers/api-fixtures.js`
- Test: `backend-api/tests/db/migration8.db.test.js`

**Interfaces:**
- Produces (skema):
  - `departments(id uuid pk, code varchar(10) unique, name varchar(150) unique, created_at)`; seed `('KI','Teknik Komputer dan Informatika')`.
  - `study_programs` + `department_id uuid not null references departments`, `degree_level varchar(2) check in ('D3','D4')`, `max_semester smallint check in (6,8)`. Up: isi kolom untuk 4 prodi, ganti `TRMG`/"Teknologi Rekayasa Multimedia Grafis" → `TMG`/"Teknologi Multimedia Grafis" (insert bila belum ada). Prodi lain yang sudah ada di DB (dibuat test lama) mendapat `department_id` KI, `degree_level 'D4'`, `max_semester 8`.
  - `academic_periods(id, start_year smallint check 2000–2100, term varchar(6) check in ('ganjil','genap'), starts_on date, ends_on date check ends_on > starts_on, is_active bool default false, created_at, unique(start_year, term))` + `CREATE UNIQUE INDEX uq_one_active_period ON academic_periods((true)) WHERE is_active`.
  - `class_groups(id, study_program_id not null references study_programs on delete restrict, cohort_year smallint check 2000–2100, section varchar(3) check ~ '^[A-Z]{1,3}$', advisor_lecturer_id uuid null references lecturers(user_id) on delete set null, created_at, updated_at, unique(study_program_id, cohort_year, section))`.
  - `students` + `cohort_year smallint null`, `class_group_id uuid null references class_groups on delete restrict`, `status varchar(10) not null default 'aktif' check in ('aktif','cuti','lulus','keluar')`, `semester_adjustment smallint not null default 0 check between -8 and 8`.
  - `admins` + `scope varchar(15) not null default 'department' check in ('department','study_program')`, `department_id uuid null references departments`, `study_program_id uuid null references study_programs on delete restrict`, `CHECK ((scope='department' AND department_id IS NOT NULL AND study_program_id IS NULL) OR (scope='study_program' AND study_program_id IS NOT NULL))`. Up: admin yang ada → `department_id` = KI (isi sebelum menambah CHECK).
  - `lecturers` + `department_id uuid null references departments`; Up: isi KI untuk yang ada.
  - `lecturer_positions(id, lecturer_id not null references lecturers(user_id) on delete cascade, position varchar(8) check in ('kajur','sekjur','kaprodi','kalab'), department_id null, study_program_id null, starts_on date not null default current_date, ends_on date null, created_at, CHECK ((position in ('kajur','sekjur') AND department_id IS NOT NULL AND study_program_id IS NULL) OR (position in ('kaprodi','kalab') AND study_program_id IS NOT NULL AND department_id IS NULL)))` + `CREATE UNIQUE INDEX uq_active_position ON lecturer_positions(position, COALESCE(department_id, study_program_id)) WHERE ends_on IS NULL`.
  - Down: kebalikan urutan (drop tabel/kolom baru; kembalikan TMG→TRMG).
- Produces (fixture): `createUser(db, { …, scope = 'department', adminStudyProgramCode = null, cohortYear = null, classGroupId = null, status = 'aktif' })` — admin selalu diberi `department_id` KI; bila `adminStudyProgramCode` diisi → `scope='study_program'`, `study_program_id` prodi itu. Fixture baru: `createPeriod(db, { startYear, term, active = false }) → id` dan `createClassGroup(db, { studyProgramCode, cohortYear, section, advisorId = null }) → id`.

- [ ] **Step 1: Tulis test migrasi gagal** — `migration8.db.test.js` (pola `migration7.db.test.js`): (a) `departments` berisi `KI`; (b) 4 prodi final ada dengan `degree_level`/`max_semester` sesuai Global Constraints dan tidak ada `TRMG`; (c) insert dua `academic_periods` `is_active=true` → error `23505`; (d) admin `scope='study_program'` tanpa `study_program_id` → error `23514`; (e) dua `kaprodi` aktif untuk prodi yang sama → `23505`, tetapi kaprodi kedua dengan `ends_on` terisi pada yang pertama → berhasil; (f) `class_groups.section = 'a1'` → `23514`.
- [ ] **Step 2:** `npx jest tests/db/migration8.db.test.js` → FAIL (relasi `departments` tidak ada).
- [ ] **Step 3:** Tulis migrasi dan perbarui `api-fixtures.js` sesuai Interfaces.
- [ ] **Step 4:** `npx jest tests/db/migration8.db.test.js` → PASS; `npm test` → semua test lama tetap PASS (fixture admin default = admin jurusan).
- [ ] **Step 5:** Uji Down di DB uji: `SISDIK_TEST_MIGRATE_URL=<url sisdik_test> npx node-pg-migrate down --migrations-dir db/migrations --migration-file-language sql --database-url-var SISDIK_TEST_MIGRATE_URL` lalu `up` lagi → keduanya sukses.
- [ ] **Step 6: Checkpoint** — laporkan hasil ke pengguna.

### Task 2: Fungsi semester

**Files:**
- Create: `backend-api/src/utils/semester.js`
- Test: `backend-api/tests/semester.test.js`

**Interfaces:**
- Produces: `computeSemester({ startYear, term }, { cohortYear, semesterAdjustment = 0 }) → number | null` (null bila periode atau `cohortYear` kosong); `semesterStatus(semester, maxSemester) → 'normal' | 'belum_mulai' | 'lewat_masa_studi' | null` (`< 1` → belum_mulai, `> max` → lewat); `periodLabel({ startYear, term }) → '2026/2027 Ganjil'`; `classGroupName(programCode, semester, section) → 'TRPL 3A'` (semester null → `'TRPL 2025-A'` memakai cohort, signature: `classGroupName(programCode, semester, section, cohortYear)`); `getActivePeriod(run) → { id, startYear, term, startsOn, endsOn } | null` (run = `query` atau `client.query`).

- [ ] **Step 1: Test gagal:** angkatan 2025 + 2026 ganjil → 3; + 2026 genap → 4; angkatan 2026 + 2026 ganjil → 1; adjustment −1 → 2; tanpa periode → null; `semesterStatus(9, 8)` → `'lewat_masa_studi'`, `(0, 6)` → `'belum_mulai'`, `(3, 6)` → `'normal'`; `periodLabel({startYear:2026, term:'genap'})` → `'2026/2027 Genap'`; `classGroupName('TRPL', 3, 'A')` → `'TRPL 3A'`; `classGroupName('TRPL', null, 'A', 2025)` → `'TRPL 2025-A'`.
- [ ] **Step 2:** `npx jest tests/semester.test.js` → FAIL.
- [ ] **Step 3:** Implementasi (fungsi murni; `getActivePeriod` = `SELECT … FROM academic_periods WHERE is_active LIMIT 1`).
- [ ] **Step 4:** → PASS.
- [ ] **Step 5: Checkpoint.**

### Task 3: Cakupan admin, `/me` admin, dan penghapusan IPK admin

**Files:**
- Create: `backend-api/src/modules/admin/scope.js`
- Modify: `backend-api/src/modules/admin/routes.js`, `controller.js`, `accounts.service.js`, `courses.service.js`, `enrollments.service.js`, `studyPrograms.service.js`, `summary.service.js`, `schema.js`; `backend-api/src/modules/auth/service.js` (`buildUser`/`getProfile` untuk admin)
- Test: `backend-api/tests/db/admin-scope.db.test.js`; perbarui `tests/db/admin-accounts.db.test.js` (gpa)

**Interfaces:**
- Produces (`scope.js`):
  - middleware `loadAdminScope(req, res, next)` → `req.adminScope = { scope: 'department'|'study_program', departmentId, studyProgramId }` (query `admins` by `req.user.id`).
  - `requireDepartmentAdmin` middleware → 403 `FORBIDDEN` bila `scope !== 'department'`.
  - `programFilter(scope) → string | null` (null = semua prodi jurusan; selain itu `studyProgramId`).
  - `resolveTargetProgram(scope, bodyStudyProgramId) → uuid` — admin prodi: selalu prodinya (nilai body diabaikan bila sama, 404 bila beda); admin jurusan: wajib ada (400 `VALIDATION_ERROR` field `studyProgramId`).
  - `deniedAudit(adminId, ipAddress, entityType, entityId)` → audit `ACCESS_DENIED`.
- `adminGuard` menjadi `[authenticate, requireRole('admin'), requirePasswordChanged, loadAdminScope]`; semua fungsi service admin mendapat parameter `scope` (pertama setelah `adminId`, atau pertama bila tidak ada `adminId`).
- Penyaringan per sumber:
  - Mahasiswa (`list/get/create/update`, `getCourseOptions`, `setSemesterCourses`): `s.study_program_id = scope prodi` bila `programFilter` tidak null.
  - Dosen: list/get boleh untuk semua admin (dosen milik jurusan); `create/update` → `requireDepartmentAdmin`.
  - `users/:id/activate|deactivate|reset-password`: admin prodi hanya untuk mahasiswa prodinya; target dosen → 403.
  - MK (`courses`): admin prodi melihat MK prodinya + MK Umum (`study_program_id IS NULL`), hanya bisa membuat/mengubah/menghapus MK prodinya (`studyProgramId` dipaksa ke prodinya; MK Umum hanya admin jurusan). `assign/unassignLecturer` mengikuti MK.
  - Prodi: `GET` semua admin (admin prodi hanya prodinya); `POST/PUT/DELETE` → `requireDepartmentAdmin`; prodi baru otomatis `department_id` jurusan admin dan wajib `degreeLevel` (`D3`/`D4`), `maxSemester` diturunkan (D3=6, D4=8). Tambahkan `degreeLevel` ke `studyProgramBodySchema` dan ke respons.
  - Ringkasan & permintaan reset: dihitung hanya untuk cakupan (admin prodi: mahasiswa prodinya, dosen tidak ditampilkan di daftar reset).
- `/me` dan respons login untuk admin menambah `adminScope: { scope, studyProgram: { id, code, name } | null }`.
- Penghapusan IPK: hapus `gpa` dari `studentCreateSchema`/`studentUpdateSchema` (zod object biasa → key tak dikenal dibuang = diabaikan); `toStudent` tetap mengembalikan `gpa` (read-only).

- [ ] **Step 1: Test gagal** `admin-scope.db.test.js` — siapkan admin jurusan, admin prodi TRPL, admin prodi MI, mahasiswa TRPL & MI, dosen, MK TRPL & MK Umum. Kasus:
  - admin TRPL `GET /admin/students` hanya berisi mahasiswa TRPL; `GET /admin/students/:idMI` → 404 dan baris `audit_logs` `ACCESS_DENIED`.
  - admin TRPL `PUT /admin/students/:idMI`, `POST /admin/users/:idMI/reset-password`, `/deactivate` → 404; `POST /admin/users/:idDosen/deactivate` → 403.
  - admin TRPL `POST /admin/students` dengan `studyProgramId` MI → 404; tanpa `studyProgramId` → mahasiswa dibuat di TRPL.
  - admin TRPL `POST /admin/lecturers`, `POST/PUT/DELETE /admin/study-programs` → 403; `GET /admin/lecturers` → 200.
  - admin TRPL `GET /admin/courses` berisi MK TRPL + MK Umum, tanpa MK MI; `PUT /admin/courses/:mkUmum` → 403; `POST /admin/courses` `studyProgramId` MI → 404.
  - admin jurusan melihat semua dan bisa semua aksi di atas.
  - `GET /me` admin TRPL → `adminScope.scope === 'study_program'`, `adminScope.studyProgram.code === 'TRPL'`.
  - `POST /admin/students` dan `PUT` dengan `gpa: 3.9` → 201/200 dan `gpa` di DB tetap `0`.
- [ ] **Step 2:** `npx jest tests/db/admin-scope.db.test.js` → FAIL.
- [ ] **Step 3:** Implementasi `scope.js`, ubah routes/controller/services sesuai Interfaces.
- [ ] **Step 4:** test baru PASS; `npm test` PASS (perbarui ekspektasi test admin lama yang mengirim/membaca `gpa` atau membuat prodi tanpa `degreeLevel`).
- [ ] **Step 5: Checkpoint.**

### Task 4: Periode akademik (khusus admin jurusan)

**Files:**
- Create: `backend-api/src/modules/admin/periods.service.js`
- Modify: `routes.js`, `controller.js`, `schema.js`
- Test: `backend-api/tests/db/admin-periods.db.test.js`

**Interfaces:**
- Rute (semua `requireDepartmentAdmin`, kecuali `GET` yang boleh semua admin):
  - `GET /admin/academic-periods` → `[{ id, startYear, term, label, startsOn, endsOn, isActive }]` urut terbaru.
  - `POST /admin/academic-periods` body `{ startYear, term, startsOn, endsOn }` → 201; duplikat → 409 `PERIOD_EXISTS`.
  - `PUT /admin/academic-periods/:id` (field sama) — periode aktif tidak boleh mengubah `startYear`/`term` → 409 `PERIOD_ACTIVE_LOCKED`.
  - `POST /admin/academic-periods/:id/activate` → nonaktifkan semua lalu aktifkan target dalam satu transaksi (`SELECT … FOR UPDATE` semua baris); audit `ADMIN_PERIOD_ACTIVATED`.
  - `DELETE /admin/academic-periods/:id` → periode aktif → 409 `PERIOD_ACTIVE_LOCKED`. *(1B menambah penjagaan "sudah punya kelas".)*
- `periodBodySchema`: `startYear` int 2000–2100, `term` enum, `startsOn`/`endsOn` `z.iso.date()`, `endsOn > startsOn` (refine, field `endsOn`).

- [ ] **Step 1: Test gagal:** CRUD dasar; admin prodi `POST` → 403, `GET` → 200; aktifkan A lalu B → hanya B `isActive` (cek DB `COUNT(*) WHERE is_active = 1`); `DELETE` periode aktif → 409; `endsOn` sebelum `startsOn` → 400 dengan `details[0].field === 'endsOn'`; duplikat → 409 `PERIOD_EXISTS`.
- [ ] **Step 2:** → FAIL. **Step 3:** implementasi. **Step 4:** → PASS + `npm test`.
- [ ] **Step 5: Checkpoint.**

### Task 5: Rombel, dosen wali, dan data akademik mahasiswa

**Files:**
- Create: `backend-api/src/modules/admin/classGroups.service.js`
- Modify: `accounts.service.js` (mahasiswa), `routes.js`, `controller.js`, `schema.js`
- Test: `backend-api/tests/db/admin-class-groups.db.test.js`

**Interfaces:**
- Consumes: `computeSemester`, `semesterStatus`, `classGroupName`, `getActivePeriod` (Task 2); `programFilter`, `resolveTargetProgram`, `deniedAudit` (Task 3).
- Rute (semua admin, tersaring cakupan):
  - `GET /admin/class-groups?studyProgramId=&cohortYear=` → `[{ id, studyProgram:{id,code,name}, cohortYear, section, name, semester, semesterStatus, advisor:{id,name}|null, studentCount }]`.
  - `POST /admin/class-groups` `{ studyProgramId?, cohortYear, section, advisorLecturerId? }` → 201; duplikat → 409 `CLASS_GROUP_EXISTS`; `section` diubah ke huruf besar sebelum validasi `^[A-Z]{1,3}$`.
  - `GET /admin/class-groups/:id` → objek di atas + `students: [{ id, nim, name, status, semester }]`.
  - `PUT /admin/class-groups/:id` `{ section?, advisorLecturerId? (null = kosongkan) }`. `cohortYear`/prodi tidak bisa diubah (diabaikan).
  - `DELETE /admin/class-groups/:id` → masih ada mahasiswa → 409 `CLASS_GROUP_IN_USE`.
  - Dosen wali harus dosen aktif; bukan dosen → 400 field `advisorLecturerId`.
- Mahasiswa: `studentCreateSchema` = `{ fullName, nim, studyProgramId?, cohortYear (int 2000–2100), classGroupId? }`; `studentUpdateSchema` menambah `cohortYear?`, `classGroupId? (null boleh)`, `status? ('aktif'|'cuti'|'lulus'|'keluar')`, `semesterAdjustment? (int −8..8)`. Rombel harus satu prodi dan satu angkatan dengan mahasiswa → 400 field `classGroupId`. `toStudent` menambah `cohortYear, classGroup:{id,name}|null, status, semesterAdjustment, semester, semesterStatus`. Audit `ADMIN_CLASS_GROUP_CREATED/UPDATED/DELETED`, `ADMIN_USER_UPDATED` (sudah ada) untuk perubahan mahasiswa.
- Massal: `POST /admin/class-groups/:id/status` `{ status }` → ubah status seluruh mahasiswa rombel (mis. wisuda → `lulus`), audit satu event `ADMIN_CLASS_GROUP_STATUS_SET` dengan `{ status, count }`.

- [ ] **Step 1: Test gagal:** dengan periode aktif 2026 ganjil: rombel TRPL 2025 A → `name 'TRPL 3A'`, `semester 3`; mahasiswa adjustment −1 → `semester 2`; tanpa periode aktif → 200 dengan `semester: null` dan `name 'TRPL 2025-A'`; admin MI `GET /admin/class-groups/:idTRPL` → 404; `section 'a'` tersimpan `'A'`; duplikat → 409; hapus rombel berisi mahasiswa → 409; mahasiswa TRPL angkatan 2024 dipasang ke rombel 2025 → 400 field `classGroupId`; status massal `lulus` → semua mahasiswa rombel `lulus`.
- [ ] **Step 2:** → FAIL. **Step 3:** implementasi. **Step 4:** → PASS + `npm test`.
- [ ] **Step 5: Checkpoint.**

### Task 6: Akun admin prodi dan jabatan dosen (khusus admin jurusan)

**Files:**
- Create: `backend-api/src/modules/admin/adminAccounts.service.js`, `backend-api/src/modules/admin/positions.service.js`
- Modify: `routes.js`, `controller.js`, `schema.js`, `accounts.service.js` (`getLecturer` menyertakan jabatan aktif)
- Test: `backend-api/tests/db/admin-accounts-scope.db.test.js`, `backend-api/tests/db/admin-positions.db.test.js`

**Interfaces:**
- Admin prodi (semua `requireDepartmentAdmin`):
  - `GET /admin/admins` → `[{ id, identifier, name, scope, studyProgram|null, isActive }]`.
  - `POST /admin/admins` `{ identifier (pola identifier yang ada), fullName, studyProgramId }` → 201, selalu `scope='study_program'`, password awal = identifier; duplikat → 409 `IDENTIFIER_TAKEN`.
  - `PUT /admin/admins/:id` `{ fullName?, studyProgramId? }`; `POST /admin/admins/:id/deactivate|activate|reset-password` → memakai `revokeUserCredentials`. Target = diri sendiri atau admin `scope='department'` → 404. Audit `ADMIN_SCOPE_ACCOUNT_CREATED/UPDATED/DEACTIVATED/ACTIVATED/PASSWORD_RESET`.
- Jabatan:
  - `GET /admin/positions?active=true` (semua admin boleh baca) → `[{ id, position, lecturer:{id,name,nip}, department|null, studyProgram|null, startsOn, endsOn }]`.
  - `POST /admin/positions` `{ lecturerId, position, studyProgramId? }` (kajur/sekjur → departemen admin; kaprodi/kalab → `studyProgramId` wajib) → 201; jabatan aktif sudah terisi → 409 `POSITION_OCCUPIED`.
  - `POST /admin/positions/:id/end` `{ endsOn? (default hari ini) }` → mengisi `ends_on`; sudah berakhir → 409 `POSITION_ENDED`.
  - Audit `ADMIN_POSITION_ASSIGNED`, `ADMIN_POSITION_ENDED`.
  - `getLecturer` menambah `positions: [{ id, position, scopeName }]` (aktif saja).

- [ ] **Step 1: Test gagal:** admin prodi akses `/admin/admins` atau `POST /admin/positions` → 403; admin jurusan buat admin prodi MI → login dengan identifier sebagai password → `mustChangePassword true` dan `adminScope.studyProgram.code 'MI'`; nonaktifkan → token lamanya 401; nonaktifkan diri sendiri → 404; kaprodi TRPL dua kali → 409 `POSITION_OCCUPIED`; end lalu tunjuk dosen lain → 201; kaprodi tanpa `studyProgramId` → 400 field `studyProgramId`; `GET /admin/lecturers/:id` memuat jabatan aktif.
- [ ] **Step 2:** → FAIL. **Step 3:** implementasi. **Step 4:** → PASS + `npm test`.
- [ ] **Step 5: Checkpoint.**

### Task 7: Import mahasiswa CSV

**Files:**
- Create: `backend-api/src/modules/admin/studentImport.js` (parse + validasi, tanpa DB), `backend-api/src/modules/admin/studentImport.service.js` (DB)
- Modify: `routes.js` (multer `memoryStorage`, `limits: { fileSize: 1024 * 1024, files: 1 }`), `controller.js`, `backend-api/scripts/import-users.js` (memakai `parseStudentCsv` untuk baris mahasiswa)
- Test: `backend-api/tests/studentImport.test.js`, `backend-api/tests/db/admin-import.db.test.js`

**Interfaces:**
- `parseStudentCsv(text: string) → { rows: [{ line, nim, fullName, cohortYear, section, email|null }], errors: [{ line, field, message }] }` — header wajib `nim,nama,angkatan,rombel` (+ `email` opsional, urutan bebas, tidak peka huruf besar); buang BOM, terima CRLF, lewati baris kosong; pemisah koma, tanda kutip `"` ditolak sebagai error baris *(keputusan perencana: format sederhana)*; maksimal 1000 baris data → error `{ line: 0, field: 'file' }`; NIM dobel di file → error di baris kedua; validasi nim (pola identifier yang ada), nama 1–150, angkatan 2000–2100, rombel `^[A-Za-z]{1,3}$` (dibesarkan), email format bila ada.
- `POST /admin/students/import` multipart field `file` + field `studyProgramId?` + `dryRun` (`'true'` default):
  - Respons `{ total, created, classGroupsCreated: ['TRPL 2025-A', …], errors: [...] }`; NIM yang sudah ada di DB → error baris field `nim`.
  - Ada error → 400 `IMPORT_INVALID` dengan `details = errors`, tidak menyimpan apa pun.
  - `dryRun='false'` tanpa error → satu transaksi: buat rombel yang belum ada, user + students (`must_change_password true`, password = NIM). Audit satu `ADMIN_STUDENTS_IMPORTED` `{ studyProgramId, count }`.
  - Bukan CSV/kosong → 400 `IMPORT_INVALID`; > 1 MB → 413 `FILE_TOO_LARGE`.

- [ ] **Step 1: Test unit gagal** (`studentImport.test.js`): BOM + CRLF + baris kosong terakhir → 2 baris valid; header kurang `angkatan` → error line 1; NIM dobel → error di baris kedua; tanda kutip → error; 1001 baris → error `file`.
- [ ] **Step 2: Test DB gagal** (`admin-import.db.test.js`): dryRun 3 baris → `created 0`, DB tidak berubah; simpan → 3 mahasiswa TRPL, rombel baru dibuat, login NIM/NIM berhasil dengan `mustChangePassword true`; satu NIM sudah ada → 400 `IMPORT_INVALID` dan tidak ada satu pun mahasiswa baru; admin MI mengirim `studyProgramId` TRPL → 404; admin jurusan tanpa `studyProgramId` → 400.
- [ ] **Step 3:** `npx jest tests/studentImport.test.js tests/db/admin-import.db.test.js` → FAIL.
- [ ] **Step 4:** implementasi; refactor `scripts/import-users.js` memakai validasi yang sama untuk baris mahasiswa.
- [ ] **Step 5:** → PASS + `npm test`.
- [ ] **Step 6: Checkpoint.**

### Task 8: Seed demo bersih

**Files:**
- Modify: `backend-api/db/seeds/demo.sql`, `backend-api/scripts/seed.js` (bila perlu), `README.md` (bagian akun demo)

**Interfaces:**
- Seed (idempoten dengan `ON CONFLICT DO NOTHING`, password = identifier, hash Argon2id dibuat lewat `seed.js` bukan hash statis bila belum ada pola): periode `2026 ganjil` aktif + `2026 genap`; rombel TRPL 2025 A/B, TRPL 2024 A, MI 2025 A; admin jurusan `ADMKI`, admin prodi `ADMTRPL`, `ADMMI`; 4 dosen (satu kajur, satu kaprodi TRPL, satu dosen wali TRPL 2025 A); ±10 mahasiswa tersebar; MK kurikulum yang sudah ada tetap dipakai.

- [ ] **Step 1:** Backup DB demo: `cd backend-api && ./scripts/backup.sh` → catat nama file dump.
- [ ] **Step 2:** Kosongkan DB demo `sisdik` (minta konfirmasi pengguna dulu), jalankan `npm run migrate:up` lalu `npm run seed` → "Seed demo berhasil dijalankan.".
- [ ] **Step 3:** Login `ADMTRPL` lewat curl `POST /api/v1/auth/login` → 200, `adminScope.studyProgram.code 'TRPL'`; `GET /admin/class-groups` hanya rombel TRPL.
- [ ] **Step 4: Checkpoint.**

### Task 9: Flutter — layanan admin, cakupan, dan form mahasiswa

**Files:**
- Modify: `mobile_app/lib/services/admin_service.dart`, `mobile_app/lib/providers/auth_provider.dart` (simpan `adminScope` dari `/me`), `mobile_app/lib/features/admin/admin_manage_screen.dart`, `admin_home_screen.dart`, `student_form_screen.dart`, `student_detail_screen.dart`, `study_program_form_screen.dart`
- Test: `mobile_app/test/admin_scope_test.dart`; perbarui `admin_accounts_test.dart`, `admin_academic_test.dart`

**Interfaces:**
- `AdminService` menambah: `getPeriods()`, `createPeriod(Map)`, `updatePeriod(id, Map)`, `activatePeriod(id)`, `deletePeriod(id)`, `getClassGroups({String? studyProgramId, int? cohortYear})`, `getClassGroup(id)`, `createClassGroup(Map)`, `updateClassGroup(id, Map)`, `deleteClassGroup(id)`, `setClassGroupStatus(id, String status)`, `getAdmins()`, `createAdmin(Map)`, `updateAdmin(id, Map)`, `setAdminActive(id, bool)`, `resetAdminPassword(id)`, `getPositions({bool activeOnly = true})`, `assignPosition(Map)`, `endPosition(id)`, `importStudents({required List<int> bytes, required String filename, String? studyProgramId, required bool dryRun})`.
- `AuthProvider.isDepartmentAdmin` (bool) dan `adminStudyProgram` (Map?) dari `user['adminScope']`.
- Form mahasiswa: hapus field IPK; tambah Angkatan (angka), Rombel (dropdown dari `getClassGroups` prodi + angkatan), Status (hanya saat edit), Penyesuaian semester (hanya saat edit, dengan teks bantuan "Kurangi 1 untuk setiap semester cuti"). Pemilih prodi disembunyikan untuk admin prodi. Detail mahasiswa menampilkan semester, rombel, status, dan IPK read-only.
- Menu kelola: admin prodi tidak melihat menu Prodi (form), Dosen (tambah/edit), Admin Prodi, Jabatan, Periode (hanya lihat periode aktif di beranda).

- [ ] **Step 1: Test widget gagal** `admin_scope_test.dart`: dengan `AuthProvider` palsu admin prodi → menu "Admin Prodi" & "Jabatan Dosen" tidak tampil, form mahasiswa tanpa field "IPK" dan tanpa pemilih prodi; admin jurusan → kedua menu tampil.
- [ ] **Step 2:** `cd mobile_app && flutter test test/admin_scope_test.dart` → FAIL.
- [ ] **Step 3:** implementasi.
- [ ] **Step 4:** `flutter analyze` → No issues; `flutter test` → semua PASS.
- [ ] **Step 5: Checkpoint.**

### Task 10: Flutter — layar periode, rombel, admin prodi, jabatan, import

**Files:**
- Create (di `mobile_app/lib/features/admin/`): `period_list_screen.dart`, `period_form_screen.dart`, `class_group_list_screen.dart`, `class_group_form_screen.dart`, `class_group_detail_screen.dart`, `admin_account_list_screen.dart`, `admin_account_form_screen.dart`, `position_list_screen.dart`, `position_form_sheet.dart`, `student_import_screen.dart`
- Modify: `admin_manage_screen.dart` (tautan menu), `pubspec.yaml` (tambah `file_picker` bila belum ada)
- Test: `mobile_app/test/admin_structure_test.dart`

**Interfaces:**
- Consumes: metode `AdminService` dan `AuthProvider` dari Task 9.
- Periode: daftar dengan lencana "Aktif"; aksi "Aktifkan" memakai `confirm_dialog.dart` dengan teks "Semester semua mahasiswa akan dihitung ulang dari periode ini."
- Rombel: daftar dikelompokkan per angkatan, menampilkan `name`, jumlah mahasiswa, dosen wali; detail menampilkan mahasiswa + aksi "Tandai lulus semua" (konfirmasi).
- Jabatan: daftar jabatan aktif per jurusan/prodi; form memilih dosen + jabatan (+ prodi untuk kaprodi/kalab); error 409 `POSITION_OCCUPIED` ditampilkan "Jabatan ini masih terisi. Akhiri jabatan sebelumnya terlebih dahulu."
- Import: pilih file `.csv` → panggil `dryRun: true` → tampilkan ringkasan (`total`, rombel baru) atau daftar error per baris → tombol "Simpan N mahasiswa" memanggil `dryRun: false`. Sertakan teks contoh header `nim,nama,angkatan,rombel,email`.

- [ ] **Step 1: Test widget gagal:** daftar periode menandai yang aktif; layar import menampilkan error baris dari respons 400 `IMPORT_INVALID` palsu dan menonaktifkan tombol simpan; tombol simpan aktif setelah pratinjau tanpa error.
- [ ] **Step 2:** `flutter test test/admin_structure_test.dart` → FAIL.
- [ ] **Step 3:** implementasi.
- [ ] **Step 4:** `flutter analyze` → No issues; `flutter test` → PASS.
- [ ] **Step 5: Checkpoint.**

### Task 11: Dokumentasi dan verifikasi akhir

**Files:**
- Modify: `docs/api-documentation.md` (rute baru + perubahan cakupan), `docs/database-design.md` (tabel baru), `docs/security-design.md` (baris Confidentiality admin bercakupan), `docs/progres.md`

- [ ] **Step 1:** Perbarui dokumen sesuai rute/tabel Task 1–7.
- [ ] **Step 2:** `cd backend-api && npm test` → semua PASS (catat jumlah test).
- [ ] **Step 3:** `cd mobile_app && flutter analyze && flutter test` → No issues, semua PASS.
- [ ] **Step 4:** Uji HP (pengguna): login `ADMKI` → buat periode & aktifkan; login `ADMTRPL` → import CSV 150 baris contoh (`dryRun` lalu simpan), lihat rombel TRPL dengan semester benar, tidak melihat data MI.
- [ ] **Step 5: Checkpoint** — laporkan ringkasan dan file yang berubah kepada pengguna untuk di-commit.
