# Fase 2A — Link Pertemuan, Pengumpulan Sekali, Penilaian: Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Link pertemuan per kelas, pengumpulan tugas teks dan/atau file yang hanya sekali dengan review, dan penilaian skor 0–100 oleh dosen pengampu.

**Architecture:** Migrasi 11 menambah `classes.meeting_url`, `assignment_submissions.answer_text` (file jadi opsional), dan tabel `assignment_grades`. Modul `students` dan `lecturers` diperluas; layar Flutter mahasiswa (detail tugas + layar review) dan dosen (pengumpulan + penilaian + link) diperbarui.

**Tech Stack:** Node/Express 5, zod 4, pg, node-pg-migrate SQL, multer; Flutter (Provider, Dio, go_router, file_picker, open_filex, url_launcher bila sudah ada — bila belum, pakai `url_launcher` sebagai dependensi baru).

**Spec:** `docs/superpowers/specs/2026-12-14-fase-2a-pertemuan-pengumpulan-nilai-design.md`

## Global Constraints
- Jangan commit/`git add` (pengguna commit sendiri). Langkah "Commit" = checkpoint saja.
- Jangan `dart format` file lama.
- Tanya pengguna sebelum mengosongkan DB demo `sisdik`.
- `answerText` ≤ 20.000 karakter; komentar ≤ 2.000; skor 0–100, maks 1 desimal; link `https://`, ≤ 500.
- Kode error: `SUBMISSION_EMPTY` (400), `ALREADY_SUBMITTED` (409), `DEADLINE_PASSED` (400), `NOT_SUBMITTED_YET` (400). Audit: `CLASS_MEETING_URL_UPDATED`, `GRADE_SAVED`.
- Teks UI Bahasa Indonesia sesuai spec §7.

## Review Focus
1. Dua POST pengumpulan bersamaan → tepat satu 201, satu 409 (indeks `uq_submission_latest`), tidak ada file yatim di disk.
2. Mahasiswa dengan kiriman lama berversi (sebelum 2A) mencoba kirim → 409.
3. `answerText` hanya spasi tanpa file → 400 `SUBMISSION_EMPTY`.
4. Dosen bukan pengampu menilai / mengubah link → 404 + `ACCESS_DENIED`.
5. Mahasiswa dikeluarkan setelah mengumpulkan → tetap muncul di daftar dosen dan bisa dinilai; mahasiswa itu tidak bisa melihat tugas.

---

### Task 1: Migrasi 11

**Files:** Create `backend-api/db/migrations/11_class_activity.sql`; Modify `backend-api/tests/helpers/api-fixtures.js`; Test `backend-api/tests/db/migration11.db.test.js`

**Interfaces:** Produces kolom/tabel spec §7.1; fixture `createSubmission(db, {assignmentId, studentId, answerText?, withFile?})` → `{id}`.

- [ ] Step 1: Test gagal: `meeting_url` `http://x` ditolak CHECK; submission tanpa teks & tanpa file ditolak; submission teks saja diterima; file setengah terisi ditolak; nilai 100.5 / -1 ditolak, 87.5 diterima; PK grade ganda ditolak.
- [ ] Step 2: `npx jest tests/db/migration11.db.test.js` → FAIL.
- [ ] Step 3: Tulis migrasi (Up/Down) + fixture.
- [ ] Step 4: Test PASS; `npm run migrate:down` lalu `migrate:up` di `sisdik_test` sukses.
- [ ] Step 5: Checkpoint.

### Task 2: Backend link pertemuan

**Files:** Modify `backend-api/src/modules/lecturers/{service,controller,routes,schema}.js`, `backend-api/src/modules/students/service.js`; Test `backend-api/tests/db/class-meeting.db.test.js`

**Interfaces:** `PUT /lecturer/classes/:classId/meeting-url` `{meetingUrl: string|null}` → `{meetingUrl}`; `meetingUrl` di `GET /lecturer/classes[/:id]` dan `GET /student/classes[/:id]`.

- [ ] Step 1: Test: pengampu simpan → mahasiswa anggota melihat `meetingUrl`; `null` menghapus; `http://` / bukan URL → 400; dosen lain → 404 + audit `ACCESS_DENIED`; audit `CLASS_MEETING_URL_UPDATED`.
- [ ] Step 2: FAIL. Step 3: implementasi. Step 4: `npm test` PASS. Step 5: Checkpoint.

### Task 3: Backend pengumpulan sekali (teks dan/atau file)

**Files:** Modify `backend-api/src/modules/students/{service,controller,schema}.js`; Test `backend-api/tests/db/student-submission.db.test.js`, update `tests/student.test.js`, `tests/db/security.db.test.js` bila mengandalkan kirim ulang.

**Interfaces:** `uploadSubmission(studentId, assignmentId, {answerText, file}, ip)` → `{submittedAt, answerText, file|null}`; `getAssignmentDetail` + `submission`, `grade`.

- [ ] Step 1: Test: teks saja 201; file saja 201; keduanya 201; kosong/spasi → `SUBMISSION_EMPTY`; > 20.000 → 400; kirim kedua → 409 `ALREADY_SUBMITTED`; kiriman lama berversi → 409; dua POST paralel → satu 201 satu 409 dan jumlah file di disk = 1; detail tugas memuat `submission`; deadline lewat → `DEADLINE_PASSED`.
- [ ] Step 2: FAIL. Step 3: implementasi (insert dulu; tangkap `23505` → 409; tulis file setelah insert, hapus bila rollback). Step 4: `npm test` PASS. Step 5: Checkpoint.

### Task 4: Backend penilaian

**Files:** Modify `backend-api/src/modules/lecturers/*`, `backend-api/src/modules/students/service.js`; Test `backend-api/tests/db/grading.db.test.js`, update `tests/db/lecturer.db.test.js`.

**Interfaces:** `getSubmissions` bentuk baru (spec §7.4); `GET /lecturer/assignments/:id/students/:studentId`; `PUT /lecturer/assignments/:id/students/:studentId/grade`.

- [ ] Step 1: Test: daftar memuat anggota yang belum mengumpulkan + ringkasan; dosen tim boleh menilai; skor 87.5 OK, 87.55 / 101 → 400; tanpa kiriman sebelum deadline → `NOT_SUBMITTED_YET`, setelah deadline OK; upsert mengganti nilai + audit `GRADE_SAVED {from, to}`; bukan anggota → 404; dosen lain → 404; mahasiswa melihat `grade` di detail tugas; anggota dikeluarkan yang punya kiriman tetap di daftar.
- [ ] Step 2: FAIL. Step 3: implementasi. Step 4: `npm test` PASS. Step 5: Checkpoint.

### Task 5: Flutter dosen — link, daftar pengumpulan, penilaian

**Files:** Modify `mobile_app/lib/services/lecturer_service.dart`, `lib/features/lecturer/{lecturer_course_detail_screen,submission_list_screen}.dart`, `lib/routes/app_router.dart`; Create `lib/features/lecturer/grading_screen.dart`; Test `mobile_app/test/lecturer_screens_test.dart`.

**Interfaces:** `setMeetingUrl(classId, String?)`, `getStudentSubmission(assignmentId, studentId)`, `saveGrade(assignmentId, studentId, double score, String? comment)`. Rute `/lecturer/assignments/:assignmentId/students/:studentId`.

- [ ] Step 1: Test: daftar menampilkan "Belum mengumpulkan", "Belum dinilai", skor `87,5`; layar penilaian menampilkan jawaban teks dan memanggil `saveGrade` dengan 87.5; skor `120` menampilkan pesan error tanpa memanggil service.
- [ ] Step 2: FAIL. Step 3: implementasi. Step 4: `flutter analyze && flutter test` PASS. Step 5: Checkpoint.

### Task 6: Flutter mahasiswa — link, jawaban, review, hasil

**Files:** Modify `mobile_app/lib/services/student_service.dart`, `lib/features/student/{assignment_detail_screen,course_detail_screen}.dart`; Create `lib/features/student/submission_review_screen.dart`; Test `mobile_app/test/student_screens_test.dart`.

**Interfaces:** `submit(assignmentId, {String? answerText, PlatformFile? file, onProgress})`. Review screen menerima opener file yang bisa di-inject (untuk test).

- [ ] Step 1: Test: tombol Periksa & Kirim nonaktif saat kosong; review: Kirim final nonaktif sampai centang dicentang (dan file dibuka bila ada); kirim memanggil service sekali dengan teks yang diketik; sudah mengumpulkan → tanpa tombol kirim, jawaban + skor + komentar tampil; tombol *Buka link pertemuan* tampil hanya bila `meetingUrl` ada.
- [ ] Step 2: FAIL. Step 3: implementasi. Step 4: `flutter analyze && flutter test` PASS. Step 5: Checkpoint.

### Task 7: Seed, dokumen, verifikasi akhir

**Files:** Modify `backend-api/db/seeds/demo.sql`, `scripts/restore.sh` (hitung `assignment_grades`), `docs/{api-documentation,database-design,security-design,progres}.md`, `README.md`.

- [ ] Step 1: Seed sesuai spec §8 (idempoten); cek di DB sementara `*_test`.
- [ ] Step 2: Perbarui dokumen.
- [ ] Step 3: `npm test`, `flutter analyze`, `flutter test` → semua PASS.
- [ ] Step 4: **Tanya pengguna** sebelum reset `sisdik` + seed ulang; lalu uji pengguna: dosen isi link → mahasiswa buka; mahasiswa jawab teks + file → review → kirim final → coba kirim lagi tidak bisa; dosen nilai 87,5 + komentar → mahasiswa melihatnya.
- [ ] Step 5: Checkpoint — ringkasan + daftar file untuk di-commit pengguna.
