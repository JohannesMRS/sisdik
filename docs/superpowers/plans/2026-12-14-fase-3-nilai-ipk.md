# Fase 3 — Nilai Akhir, Pengesahan Kaprodi, IPS/IPK, Transkrip: Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Dosen mengisi nilai akhir, koordinator mengajukan, Kaprodi mengesahkan/mengembalikan/menyetujui revisi; Admin Prodi mengimpor riwayat nilai lama; IPS/IPK dan transkrip dihitung dari nilai disahkan; `students.gpa` dipensiunkan.

**Architecture:** Migrasi 13 menambah `grade_batches`, `course_grades`, `grade_revisions` dan menghapus `students.gpa`. Modul baru `src/modules/grades/`: `scale.js` (murni: huruf/bobot, IPS/IPK), `academic-record.js` (satu-satunya query transkrip/IPK), `lecturer.service.js` (nilai kelas + revisi), `kaprodi.service.js` (antrean, sahkan, kembalikan, putus revisi), `import.service.js` (CSV admin prodi), `student.service.js`, plus controller/routes/schema. Flutter: layar nilai akhir dosen, pengesahan Kaprodi, transkrip mahasiswa, import nilai admin.

**Tech Stack:** Node/Express 5, zod 4, pg, multer (CSV, pola `admin/import`); Flutter (Provider, Dio, go_router, file_picker).

**Spec:** `docs/superpowers/specs/2026-12-14-fase-3-nilai-ipk-design.md`

## Global Constraints
- Jangan commit/`git add`; "Commit" = checkpoint: berhenti, beri daftar file + pesan commit, tunggu "sudah commit". Jangan `dart format` file lama. Tanya sebelum memperbarui DB `sisdik`.
- Skala: A ≥ 81 (4), B ≥ 71 (3), C ≥ 61 (2), D ≥ 41 (1), E < 41 (0); angka 0–100, 1 desimal. IPS/IPK = Σ(bobot×SKS)/ΣSKS, 2 desimal, setengah ke atas; tanpa SKS → `null`.
- Hanya nilai dengan batch `approved` dihitung dan terlihat mahasiswa. MK diulang: IPK memakai periode terbaru (urutan `start_year`, lalu `genap` > `ganjil`); transkrip menandai yang lama `repeated: true`.
- Status batch: `draft|submitted|approved|returned`. Kunci & ajukan hanya koordinator; semua pengampu boleh mengisi draft/`returned`.
- Kaprodi = `lecturer_positions` `position='kaprodi'`, `study_program_id` = prodi rombel kelas / prodi batch impor, `starts_on <= current_date AND (ends_on IS NULL OR ends_on >= current_date)`.
- Kode error: `GRADES_INCOMPLETE` 400, `BATCH_LOCKED` 409, `BATCH_NOT_SUBMITTED` 409, `NOTE_REQUIRED` 400, `PERIOD_NOT_STARTED` 400, `REVISION_PENDING` 409, `GRADE_NOT_APPROVED` 409, `IMPORT_INVALID` 400 (dengan `details[{row, field, message}]`), `BATCH_APPROVED` 409, `COORDINATOR_ONLY` 403, `NOT_KAPRODI` 403.
- Audit (spec §7.6) tanpa data selain ID, angka/huruf lama-baru, dan catatan.
- Teks UI Bahasa Indonesia.

## Review Focus
1. Dosen menyimpan draft bersamaan dengan koordinator mengunci → setelah `submitted` simpan ditolak 409 `BATCH_LOCKED` (batch dikunci `FOR UPDATE`).
2. Kaprodi prodi lain / jabatan berakhir kemarin membuka antrean atau mengesahkan → 404 + `ACCESS_DENIED`.
3. Mahasiswa membaca nilai kelas berstatus `submitted`/`returned` → tidak muncul di detail kelas, transkrip, maupun IPK.
4. MK diulang dengan nilai lama A dan baru C → IPK memakai C; transkrip menampilkan keduanya.
5. CSV impor berisi satu baris salah di antara 100 baris benar → 400 `IMPORT_INVALID`, nol baris tersimpan.

---

### Task 1: Migrasi 13 + skala nilai
**Files:** Create `backend-api/db/migrations/13_grades.sql`, `backend-api/src/modules/grades/scale.js`; Modify `tests/helpers/api-fixtures.js` (`createGradeBatch(db, {kind, classId?, studyProgramCode, periodId?, status, createdBy})` → id; `createCourseGrade(db, {batchId, studentId, courseId, periodId, score?, letter?})` → id); Test `tests/db/migration13.db.test.js`, `tests/grade-scale.test.js`.
**Interfaces:** `letterFor(score) → {letter, points}`; `pointsFor(letter) → number`; `gpa(rows[{credits, points}]) → number|null`.
- [ ] Test skala: 81→A/4, 80.9→B/3, 71→B, 70.9→C, 61→C, 41→D, 40.9→E, 0→E, 100→A; `gpa([{credits:3,points:4},{credits:2,points:3}])` = 3.60; `gpa([])` = null; pembulatan 3.125→3.13.
- [ ] Test migrasi: batch `class` ganda untuk kelas sama ditolak; nilai ganda (student, course, period) ditolak; score 100.5 ditolak; letter `F` ditolak; dua revisi `pending` untuk satu nilai ditolak; kolom `students.gpa` tidak ada lagi.
- [ ] FAIL → migrasi Up/Down (Down mengembalikan `students.gpa NUMERIC(3,2) NOT NULL DEFAULT 0`) + `scale.js` + fixture → PASS; down/up di `sisdik_test`. Pembaca `gpa` di backend (`auth/service.js`, `admin/accounts.service.js`) sementara mengembalikan `gpa` dari `academic-record` (Task 2) — di task ini cukup hapus kolom dari SELECT dan kembalikan `gpa: null`; test lama yang memeriksa `gpa` disesuaikan. Checkpoint.

### Task 2: Rekam akademik (transkrip/IPK) + pengalihan `gpa`
**Files:** Create `src/modules/grades/academic-record.js`, `src/modules/grades/student.service.js`, `controller.js`, `routes.js`, `schema.js`; Modify `src/app.js`, `src/modules/auth/service.js` (profil mahasiswa `gpa` = IPK hitung, `totalCredits`), `src/modules/admin/accounts.service.js`, `src/modules/lecturer/*` (daftar perwalian menambah `gpa`, `totalCredits`); Test `tests/db/academic-record.db.test.js`.
**Interfaces:** `academicRecord(studentId) → {gpa, totalCredits, semesters[{period{id,label,startYear,term}, ips, credits, courses[{courseId, code, name, credits, score, letter, points, source, repeated}]}]}`; `summaries(studentIds[]) → Map<studentId, {gpa, totalCredits}>`.
- [ ] Test: hanya batch `approved` dihitung; IPS per periode & IPK benar dengan SKS berbeda + nilai E; MK diulang memakai periode terbaru dan yang lama `repeated`; `GET /student/transcript` mengembalikan struktur di atas; profil login (`/auth/me`) `gpa` = IPK hitung; dosen wali melihat `gpa` perwalian; mahasiswa lain tidak bisa membaca transkrip orang lain (tidak ada parameter ID).
- [ ] FAIL → implementasi → `npm test` PASS. Checkpoint.

### Task 3: Nilai kelas oleh dosen + revisi
**Files:** Create `src/modules/grades/lecturer.service.js`; Modify grades `controller/routes/schema`; Test `tests/db/grades-lecturer.db.test.js`.
**Interfaces:**
- `GET /lecturer/classes/:classId/final-grades` → `{batch{id,status,reviewNote,submittedAt,reviewedAt}|null, isCoordinator, students[{studentId, name, nim, removed, score, letter, assignmentAverage, attendancePercent, revision{id,status,newScore}|null}]}`
- `PUT /lecturer/classes/:classId/final-grades/:studentId` `{score}` → simpan draft (membuat batch `draft` bila belum ada).
- `POST /lecturer/classes/:classId/final-grades/submit` → `submitted`.
- `POST /lecturer/classes/:classId/final-grades/:studentId/revisions` `{score, reason}` → 201 revisi `pending`.
- [ ] Test: pengampu non-koordinator boleh simpan draft, tidak boleh submit (403 `COORDINATOR_ONLY`); submit dengan anggota aktif tanpa nilai → 400 `GRADES_INCOMPLETE` (anggota dikeluarkan tidak wajib); setelah submit simpan → 409 `BATCH_LOCKED`; `returned` boleh diedit & diajukan ulang; kelas periode mendatang → 400 `PERIOD_NOT_STARTED`; dosen luar → 404 + `ACCESS_DENIED`; audit `FINAL_GRADE_SAVED {from,to}`; revisi hanya untuk batch `approved` (409 `GRADE_NOT_APPROVED`), revisi kedua saat pending → 409 `REVISION_PENDING`; acuan `assignmentAverage` = rata-rata skor tugas 2A kelas itu, `attendancePercent` = persen 2B.
- [ ] FAIL → implementasi → `npm test` PASS. Checkpoint.

### Task 4: Pengesahan Kaprodi
**Files:** Create `src/modules/grades/kaprodi.service.js`; Modify grades `controller/routes/schema`, `src/modules/auth/service.js` (profil dosen menambah `positions[{position, studyProgramCode}]` aktif); Test `tests/db/grades-kaprodi.db.test.js`.
**Interfaces:**
- `GET /lecturer/grade-approvals` → `{batches[{id, kind, class{id, courseCode, courseName, classGroupName}|null, studyProgram, period, submittedAt, submittedBy, studentCount}], revisions[{id, student, course, oldScore, oldLetter, newScore, newLetter, reason, requestedBy, requestedAt}]}`
- `GET /lecturer/grade-approvals/batches/:batchId` → batch + `grades[{studentId, name, nim, courseCode, score, letter}]`
- `POST …/batches/:batchId/approve`; `POST …/batches/:batchId/return` `{note}`
- `POST /lecturer/grade-approvals/revisions/:revisionId/approve|reject` `{note?}`
- [ ] Test: Kaprodi TRPL melihat batch TRPL saja; Kaprodi MI → 404 + `ACCESS_DENIED` untuk batch TRPL; jabatan berakhir → 404; dosen tanpa jabatan kaprodi aktif → 403 `NOT_KAPRODI` untuk daftar; sahkan batch non-`submitted` → 409 `BATCH_NOT_SUBMITTED`; kembalikan tanpa catatan → 400 `NOTE_REQUIRED`; setelah sahkan nilai masuk transkrip mahasiswa; setujui revisi mengubah nilai + audit `GRADE_REVISED {from,to}` dan IPK berubah; tolak revisi tidak mengubah nilai; profil dosen menampilkan `positions`.
- [ ] FAIL → implementasi → `npm test` PASS. Checkpoint.

### Task 5: Import riwayat nilai (Admin Prodi)
**Files:** Create `src/modules/grades/import.service.js`; Modify `src/modules/admin/routes.js` (atau routes grades dengan `adminGuard` + `loadAdminScope`), grades `controller/schema`; Test `tests/db/grades-import.db.test.js`.
**Interfaces:**
- `POST /admin/grade-imports?dryRun=true|false` multipart `file` (CSV ≤ 1 MB, header `nim,kode_mk,tahun_akademik,periode,nilai_angka,nilai_huruf`) → dryRun: `{rows, preview[{nim, name, courseCode, period, score, letter}]}`; simpan: 201 `{batchId, rows}` (batch `import` `submitted`).
- `GET /admin/grade-imports` → daftar batch impor prodi admin `{id, status, rows, createdAt, reviewNote}`; `DELETE /admin/grade-imports/:id` (hanya `returned`/`submitted`; `approved` → 409 `BATCH_APPROVED`).
- [ ] Test: CSV valid → batch `submitted` dengan N nilai, huruf dihitung dari angka; hanya huruf diterima; angka & huruf tidak konsisten → baris error; NIM/MK prodi lain, periode tidak ada, periode aktif/mendatang, duplikat dengan nilai yang ada, duplikat dalam file → `IMPORT_INVALID` dengan `details[{row, field, message}]` dan nol baris tersimpan; admin prodi MI tidak bisa mengimpor mahasiswa TRPL; admin jurusan boleh (prodi diambil dari mahasiswa, satu prodi per file); setelah Kaprodi sahkan, transkrip memuat nilai impor `source: import`; audit `GRADE_IMPORT_CREATED {rows}`.
- [ ] FAIL → implementasi → `npm test` PASS. Checkpoint.

### Task 6: Flutter dosen — Nilai Akhir + Pengesahan Kaprodi
**Files:** Create `mobile_app/lib/services/grade_service.dart`, `lib/features/lecturer/final_grades_screen.dart`, `lib/features/lecturer/grade_approvals_screen.dart`, `lib/features/lecturer/grade_batch_review_screen.dart`; Modify `lib/features/lecturer/lecturer_course_detail_screen.dart` (baris *Nilai Akhir* dengan status), `lib/features/lecturer/lecturer_home_screen.dart` (kartu *Pengesahan Nilai* hanya bila `positions` memuat kaprodi), `lib/features/lecturer/advisee_screen.dart` (IPK & SKS), `lib/routes/app_router.dart`; Test `mobile_app/test/grades_lecturer_test.dart`.
- [ ] Test: layar nilai menampilkan acuan tugas & hadir, mengetik `82` → huruf `A` langsung, simpan memanggil service per mahasiswa; non-koordinator tidak melihat *Kunci & ajukan*; status `submitted` membuat kolom read-only; `returned` menampilkan catatan Kaprodi; *Ajukan revisi* (batch approved) mengirim nilai + alasan; layar pengesahan menampilkan antrean, *Kembalikan* tanpa catatan dicegah, *Sahkan* memanggil service; kartu Pengesahan tidak tampil untuk dosen tanpa jabatan.
- [ ] FAIL → implementasi → `flutter analyze && flutter test` PASS. Checkpoint.

### Task 7: Flutter mahasiswa + admin import
**Files:** Create `lib/features/student/transcript_screen.dart`, `lib/features/admin/grade_import_screen.dart`; Modify `lib/features/student/course_detail_screen.dart` (nilai akhir bila disahkan), `lib/features/student/profile_screen.dart` & `home_screen.dart` (IPK hitung + SKS, tautan *Transkrip*), `lib/features/admin/student_detail_screen.dart` (IPK read-only dari API), menu Kelola admin (*Import nilai lama*), `lib/services/student_service.dart`, `lib/services/admin_service.dart`, `lib/core/validators.dart` (hapus validator IPK bila tak terpakai), `lib/routes/app_router.dart`; Test `mobile_app/test/grades_student_admin_test.dart`.
- [ ] Test: transkrip menampilkan per semester MK/SKS/huruf/IPS, IPK & total SKS, MK diulang bertanda *diulang*; IPK `null` tampil `-`; detail kelas menampilkan `A · 85,0` hanya bila ada; layar import: pilih CSV → pratinjau → error per baris tampil, *Kirim* dinonaktifkan bila ada error, kirim sukses menampilkan status *Menunggu pengesahan*.
- [ ] FAIL → implementasi → `flutter analyze && flutter test` PASS. Checkpoint.

### Task 8: Seed, dokumen, verifikasi
**Files:** Modify `backend-api/db/seeds/demo.sql`, `backend-api/scripts/restore.sh`, `docs/{api-documentation,database-design,security-design,progres}.md`, `README.md`; Create `docs/contoh-import-nilai.csv`.
- [ ] Seed (spec §7.7) idempoten: periode 2024/2025 & 2025/2026 ganjil/genap nonaktif; impor disahkan semester 1–4 untuk 2405101001–002; TRPL301 TRPL 3A draft sebagian; satu kelas TRPL berstatus `submitted`. Dicek dua kali di DB sementara `*_test`.
- [ ] Dokumen diperbarui (endpoint, migrasi 13, keamanan, progres, skenario README 10e).
- [ ] `npm test`, `flutter analyze`, `flutter test` PASS.
- [ ] **Tanya pengguna** sebelum `migrate:up && seed` di `sisdik`; uji pengguna: dosen isi nilai → koordinator ajukan → Kaprodi kembalikan → ajukan ulang → sahkan → mahasiswa melihat nilai, IPK, transkrip; revisi; import CSV contoh.
- [ ] Checkpoint — ringkasan + daftar file.
