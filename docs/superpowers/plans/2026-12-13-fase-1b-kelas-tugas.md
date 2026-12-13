# Fase 1B — Kelas per Rombel + Tugas Essay & Lampiran Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** MK diajarkan per kelas (MK × rombel × periode) dengan banyak dosen + satu koordinator dan anggota yang disalin dari rombel; dosen/mahasiswa bekerja lewat kelas; tugas berisi soal teks panjang dan lampiran dosen opsional; tabel lama `student_courses`/`lecturer_courses` dihapus.

**Architecture:** Migrasi 9 menambah `classes`, `class_lecturers`, `class_members`, `assignments.class_id` (sementara boleh NULL) dan kolom `assignments.attachment_*`. Modul admin mendapat `classes.service.js`; modul dosen/mahasiswa berpindah dari penyaring `lecturer_courses`/`student_courses` ke `class_lecturers`/`class_members (removed_at IS NULL)`. Setelah semua kode pindah, migrasi 10 menghapus tabel lama dan `assignments.course_id`, lalu `class_id` menjadi NOT NULL. Validasi file dipusatkan di satu util.

**Tech Stack:** Node/Express 5, zod 4, pg, node-pg-migrate (SQL), multer, jest + supertest (DB `sisdik_test`, rollback); Flutter + Provider + Dio + go_router + file_picker + open_filex.

**Spec:** `docs/superpowers/specs/2026-12-13-fase-1-struktur-akademik-design.md` — §7.1 (baris `classes`…`assignments`), §7.4, §7.6, §7.8 (kelas), §7.9, §7.10, §8 (1B), §9, §11.

## Global Constraints
- **Jangan `git add`/`git commit`.** Setiap "Checkpoint" = jalankan test, laporkan; pengguna commit sendiri. Jangan jalankan `dart format` pada file yang sudah ada.
- Migrasi SQL dengan `-- Up Migration` / `-- Down Migration`, bisa jalan di DB kosong. Data demo lama **tidak** dikonversi (mulai bersih).
- Respons `{ data }` / `{ error: { code, message, details } }` via `publicError`. Di luar cakupan/kepemilikan → 404 `NOT_FOUND` + `ACCESS_DENIED`; aksi khusus jurusan → 403.
- Service admin menerima objek `scope` (`req.adminScope`); filter prodi lewat `programFilter(scope)` / `deniedNotFound` di `src/modules/admin/scope.js`.
- Audit admin lewat `adminAudit(client, …)`; event baru: `ADMIN_CLASS_CREATED`, `ADMIN_CLASS_DELETED`, `ADMIN_CLASS_LECTURERS_UPDATED`, `ADMIN_CLASS_MEMBER_ADDED`, `ADMIN_CLASS_MEMBER_REMOVED`; dosen: `ASSIGNMENT_ATTACHMENT_UPLOADED`, `ASSIGNMENT_ATTACHMENT_REMOVED`; unduhan: `ASSIGNMENT_ATTACHMENT_DOWNLOADED`.
- Kelas hanya dibuat di **periode aktif**. Hanya mahasiswa `status = 'aktif'` yang disalin. Tepat satu koordinator per kelas, dan koordinator harus salah satu dosen pengampu. Tambah anggota manual hanya dari prodi yang sama. Keluarkan = isi `removed_at` (tidak dihapus). Kelas yang punya tugas tidak bisa dihapus (409 `CLASS_HAS_ASSIGNMENTS`).
- Semua dosen pengampu kelas boleh membuat/mengubah/menghapus tugas di kelasnya dan melihat semua pengumpulan.
- Soal tugas = `assignments.description`, maks **20.000** karakter. Lampiran: 1 file, **PDF/DOCX/PPTX**, maks 10 MB, ekstensi + MIME + magic bytes, disimpan acak di `uploads/assignment-attachments/`. Pengumpulan mahasiswa: PDF/DOCX/PPTX/ZIP.
- MIME PPTX: `application/vnd.openxmlformats-officedocument.presentationml.presentation` (juga terima `application/zip`, seperti DOCX).
- UI Flutter mengikuti `docs/DESIGN_SYSTEM.md` dan widget `mobile_app/lib/core/widgets/`. Copy: "Kelas Saya", "Koordinator", "Soal / instruksi", "Lampiran (opsional)", "Kelas semester ini".

## Review Focus
1. **Mahasiswa dikeluarkan dari kelas** (`removed_at` terisi) lalu membuka tugas/lampiran/upload kelas itu → 404, dan riwayat pengumpulannya tetap terlihat oleh dosen. Test di Task 5 dan Task 4.
2. **Mengubah dosen kelas tanpa koordinator / koordinator bukan pengampu / daftar dosen kosong** → 400, kelas tidak pernah tanpa koordinator. Test di Task 3.
3. **Mahasiswa dipindah rombel saat kelas rombel baru sudah ada** → otomatis jadi anggota kelas rombel baru di periode aktif; keanggotaan lama tetap. Test di Task 3.
4. **Ganti lampiran saat penulisan file gagal / tugas dihapus** → tidak ada baris DB yang menunjuk file hilang; file lama dibersihkan setelah commit. Test di Task 4 (ganti lampiran menghapus file lama; hapus tugas menghapus file lampiran).
5. **Admin prodi membuka kelas rombel prodi lain atau menambah mahasiswa prodi lain** → 404 / 400 `STUDENT_OTHER_PROGRAM`. Test di Task 3.

---

### Task 1: Migrasi 9 (kelas + lampiran) dan fixture

**Files:**
- Create: `backend-api/db/migrations/9_classes.sql`
- Modify: `backend-api/tests/helpers/api-fixtures.js`
- Test: `backend-api/tests/db/migration9.db.test.js`

**Interfaces:**
- Produces: tabel `classes (id UUID PK, course_id → courses RESTRICT, class_group_id → class_groups RESTRICT, academic_period_id → academic_periods RESTRICT, created_at, UNIQUE(course_id, class_group_id, academic_period_id))`; `class_lecturers (class_id → classes CASCADE, lecturer_id → lecturers(user_id) RESTRICT, is_coordinator BOOL NOT NULL DEFAULT false, PK(class_id, lecturer_id))` + indeks unik parsial `uq_class_coordinator ON class_lecturers(class_id) WHERE is_coordinator`; `class_members (class_id → classes CASCADE, student_id → students(user_id) RESTRICT, source VARCHAR(10) CHECK IN ('rombel','manual'), added_at TIMESTAMPTZ DEFAULT now(), removed_at TIMESTAMPTZ, PK(class_id, student_id))`; `assignments.class_id UUID NULL → classes RESTRICT` + indeks; `assignments.attachment_original_filename VARCHAR(255)`, `attachment_stored_filename VARCHAR(100)`, `attachment_mime_type VARCHAR(150)`, `attachment_size_bytes INTEGER`, `attachment_sha256 CHAR(64)` dengan CHECK `assignments_attachment_complete` (semua NULL atau semua terisi).
- Produces (fixtures): `createClass(db, { courseId, classGroupId, periodId, lecturerIds, coordinatorId, studentIds }) → classId` (mengisi `class_lecturers` dan `class_members` source `rombel`).

- [ ] **Step 1: Write the failing test** `migration9.db.test.js`: (a) dua koordinator di satu kelas → error `23505`; (b) kelas duplikat (MK+rombel+periode sama) → `23505`; (c) lampiran setengah terisi (`attachment_original_filename` saja) → `23514`; (d) `createClass` menghasilkan 1 koordinator dan anggota sesuai `studentIds`.
- [ ] **Step 2:** `cd backend-api && npx jest tests/db/migration9.db.test.js` → FAIL (relasi `classes` tidak ada).
- [ ] **Step 3:** Tulis migrasi + Down (drop kolom/tabel dalam urutan terbalik) dan `createClass`.
- [ ] **Step 4:** Test yang sama → PASS; `npm test` → semua PASS (kode lama tidak tersentuh). Uji down/up: `npm run migrate -- down` lalu `up` di `sisdik_test` (pakai `DATABASE_URL` uji).
- [ ] **Step 5: Checkpoint.**

### Task 2: Validasi file bersama (+PPTX)

**Files:**
- Create: `backend-api/src/utils/fileValidation.js`
- Modify: `backend-api/src/modules/students/service.js` (pakai util; hapus `validateFile` lokal)
- Test: `backend-api/tests/fileValidation.test.js`

**Interfaces:**
- Produces: `validateUpload(file, kinds: Array<'pdf'|'docx'|'pptx'|'zip'>, { label }) → void` — melempar 400 `VALIDATION_ERROR` (tanpa file), 413 `FILE_TOO_LARGE` (> 10 MB), 400 `FILE_TYPE_NOT_ALLOWED` dengan pesan `"File harus berupa ${daftar} yang valid."` (daftar = mis. `PDF, DOCX, atau PPTX`). `SUBMISSION_KINDS = ['pdf','docx','pptx','zip']`, `ATTACHMENT_KINDS = ['pdf','docx','pptx']`.

- [ ] **Step 1:** Test: PDF asli lolos; `.pptx` dengan magic ZIP + MIME PPTX lolos; `.pptx` berisi teks → `FILE_TYPE_NOT_ALLOWED`; `.zip` ditolak untuk `ATTACHMENT_KINDS`; 10 MB + 1 byte → 413; pesan memuat `PDF, DOCX, atau PPTX`.
- [ ] **Step 2:** Run → FAIL (modul tidak ada).
- [ ] **Step 3:** Implementasi; `students/service.js` memanggil `validateUpload(file, SUBMISSION_KINDS)`. Perbarui ekspektasi pesan lama di `tests/student.test.js` bila berubah (`PDF, DOCX, PPTX, atau ZIP`).
- [ ] **Step 4:** `npx jest tests/fileValidation.test.js tests/student.test.js` → PASS.
- [ ] **Step 5: Checkpoint.**

### Task 3: Admin — kelas rombel, dosen, anggota, sinkron otomatis

**Files:**
- Create: `backend-api/src/modules/admin/classes.service.js`
- Modify: `backend-api/src/modules/admin/{routes.js,controller.js,schema.js,accounts.service.js,classGroups.service.js,studentImport.service.js}`
- Test: `backend-api/tests/db/admin-classes.db.test.js`

**Interfaces:**
- Consumes: `getActivePeriod`, `computeSemester`, `classGroupName` (`src/utils/semester.js`); `programFilter`, `deniedNotFound`, `isProgramAdmin` (`scope.js`); `createClass`, `createPeriod`, `createClassGroup` (fixtures).
- Produces (rute, semua `adminGuard`):
  - `GET /admin/class-groups/:id/classes` → `{ period: {id,label}|null, semester, classes: [{id, course:{id,code,name,credits}, lecturers:[{id,name,isCoordinator}], memberCount, assignmentCount}], offerableCourses: [{id,code,name,credits,isGeneral}] }` — `offerableCourses` = MK prodi rombel + MK Umum dengan `semester` = semester rombel yang belum punya kelas di periode aktif.
  - `POST /admin/class-groups/:id/classes` body `{ courses: [{ courseId, lecturerIds: uuid[≥1], coordinatorId }] }` (1–20 item) → 201 `{ created: n }`. Satu transaksi. Error: 400 `NO_ACTIVE_PERIOD`, 400 `COORDINATOR_REQUIRED` (koordinator tidak ada di `lecturerIds`), 400 `LECTURER_INACTIVE`, 400 `INVALID_COURSE_SELECTION` (MK bukan prodi rombel/Umum), 409 `CLASS_EXISTS`. Menyalin anggota rombel `status='aktif'` (`source='rombel'`).
  - `GET /admin/classes/:id` → `{ id, course, classGroup:{id,name}, period:{id,label,isActive}, lecturers:[…], members:[{id,name,nim,source,removedAt}], assignmentCount }`.
  - `PUT /admin/classes/:id/lecturers` `{ lecturerIds, coordinatorId }` → ganti seluruh set (aturan koordinator sama).
  - `POST /admin/classes/:id/members` `{ studentId }` → 201; mahasiswa prodi lain → 400 `STUDENT_OTHER_PROGRAM`; anggota yang pernah dikeluarkan → `removed_at = NULL`, `source='manual'`; sudah aktif → 409 `MEMBER_EXISTS`.
  - `DELETE /admin/classes/:id/members/:studentId` → isi `removed_at`.
  - `DELETE /admin/classes/:id` → 409 `CLASS_HAS_ASSIGNMENTS` bila ada tugas.
  - Kelas milik prodi lain (lewat rombelnya) → 404 + `ACCESS_DENIED`.
- Produces (fungsi): `syncStudentToGroupClasses(client, studentId, classGroupId) → Promise<void>` — memasukkan mahasiswa ke semua kelas rombel itu di periode aktif (`ON CONFLICT DO UPDATE SET removed_at = NULL` hanya bila `source='rombel'`); dipanggil di create/update mahasiswa (bila `classGroupId` berubah) dan import.

- [ ] **Step 1: Write the failing tests** (`admin-classes.db.test.js`, data dibuat dengan fixture): buka 2 MK untuk rombel → 2 kelas, anggota = hanya mahasiswa `aktif` (yang `cuti` tidak); MK semester lain → 400 `INVALID_COURSE_SELECTION`; tanpa periode aktif → 400 `NO_ACTIVE_PERIOD` (nonaktifkan periode di transaksi uji); `coordinatorId` di luar `lecturerIds` → 400 `COORDINATOR_REQUIRED`; `PUT lecturers` dengan `lecturerIds: []` → 400; buka ulang MK sama → 409 `CLASS_EXISTS`; keluarkan lalu tambah kembali → aktif lagi; tambah mahasiswa MI ke kelas TRPL → 400 `STUDENT_OTHER_PROGRAM`; admin MI membuka kelas TRPL → 404; hapus kelas bertugas → 409; pindahkan mahasiswa ke rombel B lewat `PUT /admin/students/:id {classGroupId}` → jadi anggota kelas B, keanggotaan kelas A tetap; import CSV ke rombel yang punya kelas → anggota baru masuk kelas.
- [ ] **Step 2:** `npx jest tests/db/admin-classes.db.test.js` → FAIL (404 rute).
- [ ] **Step 3:** Implementasi service, schema zod, rute, audit; panggil `syncStudentToGroupClasses` di `accounts.service` (create/update) dan `studentImport.service`.
- [ ] **Step 4:** Test file → PASS; `npm test` → semua PASS.
- [ ] **Step 5: Checkpoint.**

### Task 4: Dosen — Kelas Saya, tugas per kelas, lampiran, perwalian

**Files:**
- Modify: `backend-api/src/modules/lecturers/{routes.js,controller.js,schema.js,service.js}`
- Test: `backend-api/tests/db/lecturer.db.test.js` (perbarui ke kelas), `backend-api/tests/db/lecturer-attachments.db.test.js` (baru), `backend-api/tests/lecturer.test.js` (perbarui rute)

**Interfaces:**
- Consumes: `validateUpload`, `ATTACHMENT_KINDS` (Task 2); `createClass` (Task 1).
- Produces (rute `lecturerGuard`; rute `/lecturer/courses*` dihapus):
  - `GET /lecturer/classes` → kelas periode aktif tempat ia mengajar: `[{id, course:{code,name,credits,semester}, classGroupName, period:{label}, isCoordinator, lecturers:[{name,isCoordinator}], memberCount, schedules}]` (jadwal dari `course_schedules` MK).
  - `GET /lecturer/classes/:classId` → detail + `assignments:[{id,title,description,deadline,submissionCount,attachment:{filename,sizeBytes}|null,createdBy:{name}}]` (semua tugas kelas, bukan hanya buatannya).
  - `POST /lecturer/classes/:classId/assignments` `{title, description ≤ 20000, deadline}` → 201.
  - `PUT/DELETE /lecturer/assignments/:assignmentId` — boleh oleh semua pengampu kelas; DELETE juga menghapus file lampiran setelah commit; tugas berpengumpulan tetap 409 seperti sekarang.
  - `PUT /lecturer/assignments/:assignmentId/attachment` (multipart `file`, `ATTACHMENT_KINDS`) → `{filename, sizeBytes}`; mengganti file lama (file lama dihapus setelah commit).
  - `DELETE /lecturer/assignments/:assignmentId/attachment` → 204.
  - `GET /lecturer/assignments/:assignmentId/attachment` → file (header `Content-Disposition` seperti unduhan pengumpulan, `utils/filename.js`).
  - `GET /lecturer/assignments/:assignmentId/submissions` dan `/lecturer/submissions/:id/file` — kepemilikan lewat `class_lecturers`; pengumpulan anggota yang sudah dikeluarkan tetap tampil.
  - `GET /lecturer/home/assignments` → tugas semua kelasnya di periode aktif.
  - `GET /lecturer/advisees` → `[{classGroup:{id,name}, students:[{id,name,nim,status,semester}]}]` untuk rombel yang ia walikan.
  - Dosen bukan pengampu → 404 + `ACCESS_DENIED`.

- [ ] **Step 1: Write the failing tests:** dosen kedua (bukan pembuat) di kelas yang sama bisa mengubah tugas dan melihat pengumpulan; dosen kelas lain → 404; deskripsi 20.001 karakter → 400; unggah lampiran PPTX → 200 lalu unduh → isi identik (SHA-256 sama); ganti lampiran → file lama hilang dari disk; hapus tugas berlampiran tanpa pengumpulan → file hilang dari disk; lampiran `.zip` → 400 `FILE_TYPE_NOT_ALLOWED`; `/lecturer/advisees` hanya rombel walian.
- [ ] **Step 2:** Run → FAIL.
- [ ] **Step 3:** Implementasi. Unggah: tulis file ke path acak → transaksi UPDATE kolom lampiran + audit → commit → hapus file lama; bila transaksi gagal, hapus file baru.
- [ ] **Step 4:** `npx jest tests/db/lecturer.db.test.js tests/db/lecturer-attachments.db.test.js tests/lecturer.test.js` → PASS; `npm test` → PASS.
- [ ] **Step 5: Checkpoint.**

### Task 5: Mahasiswa — kelas saya, soal & lampiran

**Files:**
- Modify: `backend-api/src/modules/students/{routes.js,controller.js,schema.js,service.js}`
- Test: `backend-api/tests/student.test.js`, `backend-api/tests/db/security.db.test.js` (perbarui ke kelas), `backend-api/tests/db/student-classes.db.test.js` (baru)

**Interfaces:**
- Produces (rute `/student/courses*` diganti):
  - `GET /student/classes` → semua kelas tempat ia anggota aktif, terbaru dulu: `[{id, course:{code,name,credits,semester}, classGroupName, period:{id,label,isActive}, lecturers:[{name,isCoordinator}], schedules}]`.
  - `GET /student/classes/:classId` → detail + `assignments` (dengan `attachment`).
  - `GET /student/assignments/:assignmentId` → + `description` (soal), `attachment:{filename,sizeBytes}|null`, `classId`.
  - `GET /student/assignments/:assignmentId/attachment` → file + audit `ASSIGNMENT_ATTACHMENT_DOWNLOADED`.
  - Home, riwayat, upload: kepemilikan lewat `class_members` dengan `removed_at IS NULL`.
- [ ] **Step 1: Write the failing tests:** anggota melihat kelas periode aktif dan riwayat periode lama; mahasiswa dikeluarkan → kelas hilang dari daftar, tugas/lampiran/upload → 404 + `ACCESS_DENIED`; unduh lampiran → isi identik; tugas tanpa lampiran → `attachment: null`, unduh → 404; upload PPTX asli → 201.
- [ ] **Step 2:** Run → FAIL.
- [ ] **Step 3:** Implementasi; matriks `security.db.test.js` dipindah ke fixture kelas tanpa mengurangi skenario.
- [ ] **Step 4:** `npm test` → semua PASS.
- [ ] **Step 5: Checkpoint.**

### Task 6: Lepas model lama (admin, migrasi 10, seed)

**Files:**
- Create: `backend-api/db/migrations/10_drop_legacy_enrollments.sql`
- Delete: `backend-api/src/modules/admin/enrollments.service.js`, `backend-api/tests/db/admin-enrollments.db.test.js`
- Modify: `backend-api/src/modules/admin/{routes.js,controller.js,schema.js,accounts.service.js,courses.service.js,summary.service.js}`, `backend-api/db/seeds/demo.sql`, `backend-api/scripts/seed.js`, `backend-api/scripts/restore.sh`, `backend-api/tests/db/admin-courses.db.test.js`, `backend-api/tests/db/admin-accounts.db.test.js`, `backend-api/tests/helpers/api-fixtures.js`
- Test: `backend-api/tests/db/migration10.db.test.js`

**Interfaces:**
- Removes: rute `/admin/students/:id/semesters/*`, `POST/DELETE /admin/courses/:id/lecturers*`.
- Changes: detail mahasiswa `semesters` → `classes: [{id, course:{code,name,credits}, period:{label,isActive}, removedAt}]`; detail dosen `courses` → `classes: [{id, course:{code,name}, classGroupName, period:{label}, isCoordinator}]`; detail MK `lecturers` → `classes: [{id, classGroupName, period:{label}, lecturers:[{name,isCoordinator}], memberCount}]`; MK yang punya kelas → ubah semester/prodi 409 `COURSE_IN_USE`, hapus 409 `COURSE_IN_USE`.
- Migrasi 10: `DROP TABLE student_courses, lecturer_courses`; `assignments.course_id` dihapus; `assignments.class_id SET NOT NULL`. Down: buat ulang tabel lama (tanpa data) dan `course_id` NULL.
- Seed: periode 2026 ganjil aktif; kelas TRPL 3A (TRPL301 koordinator Kaprodi + dosen MI sebagai anggota tim, TRPL302, MK Umum UMM301), TRPL 3B (TRPL301), MI 3A (MI301, MI302); dua tugas dengan soal teks multi-paragraf (satu deadline +7 hari, satu +14 hari), tanpa lampiran (file lampiran tidak di-seed).

- [ ] **Step 1:** `migration10.db.test.js`: `student_courses` tidak ada; insert tugas tanpa `class_id` → `23502`. Perbarui test admin yang memakai rute/fixture lama.
- [ ] **Step 2:** Run → FAIL.
- [ ] **Step 3:** Implementasi; `grep -rn "student_courses\|lecturer_courses\|course_id" src scripts db/seeds` hanya menyisakan `classes.course_id`/`course_schedules`.
- [ ] **Step 4:** `npm test` → semua PASS; seed dicek di DB sementara `sisdik_seedcheck_test` (dibuat, migrate, seed 2×, cek jumlah kelas = 6 dan anggota TRPL 3A = 3, lalu drop).
- [ ] **Step 5: Checkpoint.**

### Task 7: Flutter admin — kelas rombel dan detail kelas

**Files:**
- Create: `mobile_app/lib/features/admin/class_group_classes_screen.dart`, `mobile_app/lib/features/admin/class_detail_screen.dart`
- Delete: `mobile_app/lib/features/admin/semester_courses_screen.dart`, `mobile_app/test/admin_semester_courses_test.dart`
- Modify: `mobile_app/lib/services/admin_service.dart`, `mobile_app/lib/routes/app_router.dart`, `mobile_app/lib/features/admin/{class_group_detail_screen.dart,student_detail_screen.dart,lecturer_detail_screen.dart,course_detail_screen.dart}`
- Test: `mobile_app/test/admin_classes_test.dart`, perbarui `admin_accounts_test.dart`/`admin_academic_test.dart`

**Interfaces:**
- Produces (`AdminService`): `getGroupClasses(groupId)`, `openClasses(groupId, List<Map> courses)`, `getClass(id)`, `setClassLecturers(id, lecturerIds, coordinatorId)`, `addClassMember(id, studentId)`, `removeClassMember(id, studentId)`, `deleteClass(id)`.
- Rute: `/admin/class-groups/:id/classes`, `/admin/classes/:id`.
- `ClassGroupClassesScreen`: daftar kelas yang sudah dibuka + tombol "Buka kelas" → lembar: centang MK dari `offerableCourses`, per MK pilih dosen (multi) dan koordinator (radio di antara dosen terpilih); tombol Simpan nonaktif sampai tiap MK tercentang punya koordinator. Tanpa periode aktif → pesan "Belum ada periode aktif. Minta admin jurusan mengaktifkan periode."
- `ClassDetailScreen`: dosen (badge "Koordinator", ubah lewat lembar), anggota aktif + "Dikeluarkan" terpisah, tambah anggota (cari mahasiswa prodi yang sama), keluarkan dengan konfirmasi, hapus kelas (409 tampil sebagai pesan server).
- `class_group_detail_screen` mendapat baris "Kelas semester ini"; detail mahasiswa/dosen/MK menampilkan `classes`.

- [ ] **Step 1: Write the failing widget tests:** Simpan nonaktif sampai koordinator dipilih, lalu `openClasses` dipanggil dengan `{courseId, lecturerIds, coordinatorId}`; pesan tanpa periode aktif; detail kelas memisahkan anggota aktif dan dikeluarkan, dan "Keluarkan" memanggil `removeClassMember` setelah konfirmasi.
- [ ] **Step 2:** `cd mobile_app && flutter test test/admin_classes_test.dart` → FAIL.
- [ ] **Step 3:** Implementasi.
- [ ] **Step 4:** `flutter analyze && flutter test` → No issues, semua PASS.
- [ ] **Step 5: Checkpoint.**

### Task 8: Flutter dosen — Kelas Saya, form soal + lampiran, perwalian

**Files:**
- Modify: `mobile_app/lib/services/lecturer_service.dart`, `mobile_app/lib/features/lecturer/{lecturer_courses_screen.dart,lecturer_course_detail_screen.dart,assignment_form_screen.dart,lecturer_home_screen.dart,submission_list_screen.dart}`, `mobile_app/lib/routes/app_router.dart`
- Create: `mobile_app/lib/features/lecturer/advisee_screen.dart`
- Test: `mobile_app/test/lecturer_screens_test.dart`

**Interfaces:**
- Produces (`LecturerService`): `getClasses()`, `getClass(classId)`, `createAssignment(classId, title, description, deadline)`, `updateAssignment(...)` (sama), `uploadAttachment(assignmentId, PlatformFile)`, `removeAttachment(assignmentId)`, `downloadAttachment(assignmentId) → {bytes, filename}`, `getAdvisees()`.
- Form tugas: "Judul", "Soal / instruksi" (multiline, `minLines: 6`, penghitung `x/20000`), "Lampiran (opsional)" (pilih PDF/DOCX/PPTX; tampil nama + tombol hapus), "Deadline". Simpan = buat/ubah tugas lalu unggah/hapus lampiran bila berubah; bila unggah gagal, tugas tetap tersimpan dan pesan server tampil.
- "Kelas Saya": kartu per kelas (`TRPL301 · Pemrograman Mobile`, `TRPL 3A`, badge "Koordinator"); bagian "Rombel perwalian" bila `getAdvisees()` tidak kosong → `AdviseeScreen`.
- [ ] **Step 1: Write the failing tests:** form mengirim soal panjang dan memanggil `uploadAttachment` setelah tugas dibuat; file `.zip` tidak bisa dipilih (filter ekstensi) — cukup uji `allowedExtensions == ['pdf','docx','pptx']` via picker yang di-inject; badge "Koordinator" tampil; detail tugas menampilkan nama lampiran.
- [ ] **Step 2:** Run → FAIL.
- [ ] **Step 3:** Implementasi (pola unduh/buka file mengikuti `submission_list_screen.dart`).
- [ ] **Step 4:** `flutter analyze && flutter test` → PASS.
- [ ] **Step 5: Checkpoint.**

### Task 9: Flutter mahasiswa — kelas, soal, unduh lampiran

**Files:**
- Modify: `mobile_app/lib/services/student_service.dart`, `mobile_app/lib/features/student/{courses_screen.dart,course_detail_screen.dart,assignment_detail_screen.dart,home_screen.dart}`, `mobile_app/lib/routes/app_router.dart`
- Test: `mobile_app/test/student_screens_test.dart`

**Interfaces:**
- Produces (`StudentService`): `getClasses()`, `getClassDetail(classId)`, `downloadAttachment(assignmentId)`; upload menerima `.pptx` (`allowedExtensions: ['pdf','docx','pptx','zip']`).
- Mata Kuliah: bagian periode aktif di atas, periode lama di bawah ("Riwayat"); kartu menampilkan dosen (koordinator diberi tanda).
- Detail tugas: soal tampil utuh (`SelectableText`), tombol "Unduh lampiran" bila ada.
- [ ] **Step 1: Write the failing tests:** kelas periode aktif dan riwayat dipisah; soal multi-paragraf tampil utuh; tombol lampiran muncul hanya bila `attachment != null`.
- [ ] **Step 2:** Run → FAIL.
- [ ] **Step 3:** Implementasi.
- [ ] **Step 4:** `flutter analyze && flutter test` → PASS.
- [ ] **Step 5: Checkpoint.**

### Task 10: Data demo, dokumentasi, verifikasi akhir

**Files:**
- Modify: `docs/api-documentation.md`, `docs/database-design.md`, `docs/security-design.md`, `docs/progres.md`, `README.md` (akun & alur demo)

- [ ] **Step 1:** **Tanya pengguna** sebelum mengosongkan DB demo `sisdik`; lalu `DROP SCHEMA public CASCADE; CREATE SCHEMA public;`, `npm run migrate:up && npm run seed`. File lama di `backend-api/uploads/` boleh dihapus pengguna.
- [ ] **Step 2:** Perbarui dokumen (rute kelas/dosen/mahasiswa, tabel migrasi 9–10, baris keamanan lampiran & keanggotaan kelas, progres).
- [ ] **Step 3:** `cd backend-api && npm test` → semua PASS; `cd mobile_app && flutter analyze && flutter test` → No issues, semua PASS.
- [ ] **Step 4:** Uji pengguna (browser/HP): `ADMTRPL` buka kelas TRPL 3A semester ini → dosen `198502022010012002` buat tugas dengan soal + lampiran PPTX → mahasiswa `2505101001` melihat soal, unduh lampiran, kumpulkan PPTX → dosen kedua melihat pengumpulan → admin keluarkan mahasiswa → tugas tidak lagi terlihat olehnya.
- [ ] **Step 5: Checkpoint** — ringkasan + daftar file untuk di-commit pengguna.
