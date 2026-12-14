# Fase 2B — Presensi Kode + Wajah Opsional: Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Dosen membuka sesi presensi berkode 6 digit (tetap selama sesi, wajah opsional); mahasiswa mengisi sekali; Alpa otomatis; dosen mengubah status; rekap dan riwayat.

**Architecture:** Migrasi 12 menambah `attendance_sessions`, `attendance_records`, `attendance_attempts`. Modul baru `src/modules/attendance/` (service, controller, routes, schema) untuk rute dosen dan mahasiswa. Verifikasi wajah memakai ulang `callFaceService('/verify')` + tantangan dari `auth/service.js` lewat helper baru `matchFaceForUser(userId, challengeId, selfie, selfieTurn)`. Flutter: layar sesi + rekap dosen, kartu presensi + riwayat mahasiswa, `FaceCameraScreen` mode `capture`.

**Tech Stack:** Node/Express 5, zod 4, pg, multer; Flutter (Provider, Dio, go_router, camera).

**Spec:** `docs/superpowers/specs/2026-12-14-fase-2b-presensi-design.md`

## Global Constraints
- Jangan commit/`git add`; "Commit" = checkpoint. Jangan `dart format` file lama. Tanya sebelum memperbarui DB `sisdik`.
- Kode 6 digit `crypto.randomInt(0, 1_000_000)` dipad nol; hash SHA-256(`sessionId:code`); `code_plain` di-NULL-kan saat tutup.
- Durasi 5–60 menit (bawaan 15); pertemuan 1–32; satu sesi terbuka per kelas; maks 5 percobaan kode salah.
- Kode error: `SESSION_ALREADY_OPEN` 409, `MEETING_EXISTS` 409, `SESSION_CLOSED` 400, `ALREADY_RECORDED` 409, `INVALID_CODE` 400, `TOO_MANY_ATTEMPTS` 429, `FACE_NOT_ENROLLED` 400, `FACE_INVALID` 401, `FACE_LIVENESS_FAILED` 401, `FACE_SERVICE_UNAVAILABLE` 503, `SESSION_HAS_RECORDS` 409.
- Respons mahasiswa tidak pernah memuat kode.
- Teks UI Bahasa Indonesia sesuai spec §7.4.

## Review Focus
1. Mahasiswa mengirim identifier/ID orang lain di body saat wajib wajah → verifikasi tetap memakai embedding akun yang login.
2. Sesi lewat `closes_at` tetapi belum ditutup eksplisit → check-in 400 `SESSION_CLOSED`; sesi baru bisa dibuka.
3. Percobaan ke-6 dengan kode **benar** setelah 5 salah → tetap 429.
4. Anggota dikeluarkan setelah hadir → catatannya tetap di rekap; tidak bisa check-in sesi baru.
5. Dua check-in bersamaan untuk mahasiswa yang sama → satu 201, satu 409 (PK `attendance_records`).

---

### Task 1: Migrasi 12
**Files:** Create `backend-api/db/migrations/12_attendance.sql`; Modify `tests/helpers/api-fixtures.js` (`createAttendanceSession(db, {classId, lecturerId, meetingNumber, code?, requireFace?, closed?})` → `{id, code}`); Test `tests/db/migration12.db.test.js`.
- [ ] Test: dua sesi terbuka satu kelas ditolak (23505); nomor pertemuan ganda ditolak; status di luar 4 nilai ditolak; meeting_number 0/33 ditolak; catatan ganda ditolak.
- [ ] FAIL → migrasi (Up/Down) + fixture → PASS; down/up di `sisdik_test`. Checkpoint.

### Task 2: Backend sesi dosen
**Files:** Create `backend-api/src/modules/attendance/{service,controller,routes,schema}.js`; Modify `src/app.js` (daftarkan router); Test `tests/db/attendance-lecturer.db.test.js`.
**Interfaces:** `openSession`, `listSessions`, `getSession`, `closeSession`, `deleteSession`, `setStatus`, `getRecap` (spec §7.3).
- [ ] Test: buka → 201 dengan kode 6 digit & hash cocok, audit tanpa kode; nomor bawaan = maks+1; sesi kedua saat terbuka → 409; sesi kedaluwarsa dianggap tertutup sehingga sesi baru boleh; durasi 4/61 → 400; dosen lain → 404 + `ACCESS_DENIED`; tutup → `code_plain` NULL; detail sesi tertutup: anggota tanpa catatan = `alpa`; ubah status → audit `{from,to}`; hapus sesi bercatatan → 409; rekap menghitung H/I/S/A + persen (Hadir ÷ sesi tertutup).
- [ ] FAIL → implementasi → `npm test` PASS. Checkpoint.

### Task 3: Backend check-in mahasiswa (+ wajah)
**Files:** Modify `src/modules/attendance/*`, `src/modules/auth/service.js` (ekstrak `matchFaceForUser`, `verifyFace` login memakainya); Test `tests/db/attendance-student.db.test.js`, pastikan `tests/db/*face*`/auth tetap lulus.
- [ ] Test (mock `callFaceService`): kode benar → 201 `hadir/code`; kode salah → `INVALID_CODE`, ke-6 → 429 meski benar; sudah tercatat → 409; sesi tutup/kedaluwarsa → `SESSION_CLOSED`; bukan anggota / dikeluarkan → 404; wajib wajah tanpa foto → 400; tanpa enrol → `FACE_NOT_ENROLLED`; cocok+liveness → 201 `code_face`; tidak cocok → 401 dan percobaan kode tidak bertambah; face service error → 503; `GET /student/classes/:id/attendance` tanpa kode, dengan riwayat + ringkasan.
- [ ] FAIL → implementasi → `npm test` PASS. Checkpoint.

### Task 4: Flutter dosen
**Files:** Create `mobile_app/lib/services/attendance_service.dart`, `lib/features/lecturer/attendance_session_screen.dart`, `lib/features/lecturer/attendance_recap_screen.dart`; Modify `lib/features/lecturer/lecturer_course_detail_screen.dart`, `lib/routes/app_router.dart`; Test `mobile_app/test/attendance_lecturer_test.dart`.
- [ ] Test: sheet Buka presensi mengirim pertemuan/durasi/wajib wajah; layar sesi menampilkan kode `482 913`, `1/3 hadir`, ubah status Budi → Izin memanggil service; Tutup sekarang memanggil close; rekap menampilkan `50%`.
- [ ] FAIL → implementasi → `flutter analyze && flutter test` PASS. Checkpoint.

### Task 5: Flutter mahasiswa + kamera wajah mode capture
**Files:** Modify `lib/features/student/course_detail_screen.dart`, `lib/features/auth/face_camera_screen.dart` (mode `capture` mengembalikan `{challengeId, selfie, selfieTurn}`), `lib/routes/app_router.dart`; Create `lib/features/student/attendance_card.dart`; Test `mobile_app/test/attendance_student_test.dart`.
- [ ] Test: kartu tampil hanya bila `openSession`; tombol Hadir nonaktif sampai 6 digit; check-in tanpa wajah memanggil service dengan kode; wajib wajah → tombol "Lanjut verifikasi wajah" memanggil capture yang di-inject lalu service dengan foto; sudah tercatat → teks "Anda tercatat Hadir"; riwayat + persen tampil; error `INVALID_CODE` tampil.
- [ ] FAIL → implementasi → `flutter analyze && flutter test` PASS. Checkpoint.

### Task 6: Seed, dokumen, verifikasi
**Files:** Modify `backend-api/db/seeds/demo.sql`, `scripts/restore.sh`, `docs/{api-documentation,database-design,security-design,progres}.md`, `README.md`.
- [ ] Seed (spec §8) idempoten, dicek di DB sementara `*_test`.
- [ ] Dokumen diperbarui.
- [ ] `npm test`, `flutter analyze`, `flutter test` PASS.
- [ ] **Tanya pengguna** sebelum `migrate:up && seed` di `sisdik`; uji pengguna: dosen buka sesi (tanpa wajah) → mahasiswa isi kode → kode salah 5× → 429; sesi wajib wajah di HP; dosen ubah status → rekap.
- [ ] Checkpoint — ringkasan + daftar file.
