# Fase 4A — Jadwal Kuliah, Pengumuman, Kalender Akademik, Beranda: Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Admin prodi mengisi jadwal per kelas tanpa bentrok; admin dan dosen membuat pengumuman bersasaran; admin jurusan mengelola kalender akademik; Beranda mahasiswa/dosen/admin menampilkan jadwal hari ini, pengumuman, dan agenda terdekat.

**Architecture:** Migrasi 14 menambah `class_schedules` (exclusion constraint ruang via `btree_gist`), `announcements`, `academic_events` dan menghapus `course_schedules`. Modul backend baru `src/modules/schedules/` (jadwal + bentrok), `src/modules/announcements/` (sasaran + visibilitas), `src/modules/calendar/` (agenda), `src/modules/home/` (`GET /home` ringkas per role). Flutter: layar jadwal di detail kelas admin, Jadwal Mingguan dosen, Pengumuman (daftar/detail/form), Kalender (+ kelola admin jurusan), kartu Beranda baru.

**Tech Stack:** Node/Express 5, zod 4, pg (PostgreSQL `btree_gist`); Flutter (Provider, Dio, go_router, url_launcher).

**Spec:** `docs/superpowers/specs/2026-12-15-fase-4a-jadwal-pengumuman-kalender-design.md`

## Global Constraints
- Jangan commit/`git add`; "Commit" = checkpoint: berhenti, beri daftar file + pesan commit, tunggu "sudah commit". Jangan `dart format` file lama. Tanya sebelum memperbarui DB `sisdik`.
- Jadwal: `day_of_week` 1–6 (Senin–Sabtu; 7 ditolak), jam 06:00–22:00, `end_time > start_time`, ruang di-trim + huruf besar, ≤ 30 karakter. Rentang beririsan = bentrok; selesai = mulai **tidak** bentrok (rentang setengah terbuka `[start, end)`).
- Kode error jadwal: `ROOM_CONFLICT` 409, `LECTURER_CONFLICT` 409, `CLASS_GROUP_CONFLICT` 409 (body `details{classLabel, dayOfWeek, startTime, endTime}`), `PERIOD_CLOSED` 400.
- Pengumuman: judul ≤ 150, isi ≤ 5.000, teks polos; `scope department|study_program|class`, `audience all|students|lecturers`, saringan `cohortYear`/`classGroupId` hanya untuk `study_program`. Urutan: `pinned DESC, created_at DESC`; halaman 20. Kedaluwarsa (`expires_at <= now()`) tidak tampil kecuali di `/announcements/mine`.
- Kalender: `kind kuliah|uts|uas|libur|lainnya`, `ends_on >= starts_on`, hanya admin jurusan menulis (admin prodi 403 `FORBIDDEN`).
- "Hari ini" = tanggal/hari menurut zona `Asia/Jakarta` (`(now() AT TIME ZONE 'Asia/Jakarta')`), ISO dow 1–7.
- Audit: `CLASS_SCHEDULE_CREATED/UPDATED/DELETED`, `ANNOUNCEMENT_CREATED/UPDATED/DELETED {scope, targetId}`, `ACADEMIC_EVENT_CREATED/UPDATED/DELETED`. Data milik prodi lain → 404 + `ACCESS_DENIED`.
- Teks UI Bahasa Indonesia; format jadwal memakai `formatSchedule` yang sudah ada (`Senin · 08:00–09:40 · A101`).

## Review Focus
1. Mahasiswa yang dikeluarkan dari kelas (`removed_at` terisi) atau pindah rombel → pengumuman kelas/rombel lama tidak lagi tampil di Beranda maupun daftar.
2. Admin menambah dosen pengampu ke kelas yang jadwalnya beririsan dengan kelas lain dosen itu → 409 `LECTURER_CONFLICT`, pengampu tidak berubah.
3. Ubah slot jadwal ke jam yang hanya beririsan dengan dirinya sendiri → diterima (slot yang diubah dikecualikan dari cek bentrok).
4. Dua admin menyimpan slot ruang yang sama bersamaan → satu 201, satu 409 `ROOM_CONFLICT` (constraint DB, bukan error 500).
5. Pengumuman berisi `<b>` / tautan `javascript:` → tampil sebagai teks polos; hanya tautan `https://` yang bisa diketuk.

---

### Task 1: Migrasi 14 + jadwal per kelas (backend)
**Files:** Create `backend-api/db/migrations/14_schedules_announcements_calendar.sql`, `src/modules/schedules/{service,controller,routes,schema}.js`; Modify `src/app.js`, `src/modules/students/service.js` & `src/modules/lecturers/service.js` (baca `class_schedules` per `class_id`, bukan `course_schedules`), `src/modules/admin/classes.service.js` (`setClassLecturers` memanggil cek bentrok dosen), `tests/helpers/api-fixtures.js` (`createClassSchedule(db, {classId, dayOfWeek, startTime, endTime, room})` → id); Test `tests/db/migration14.db.test.js`, `tests/db/schedules.db.test.js`.
**Interfaces (Produces):**
- `listSchedules(admin, classId) → [{id, dayOfWeek, startTime:'HH:MM', endTime, room}]`; `createSchedule(admin, classId, body)`, `updateSchedule(admin, classId, id, body)`, `deleteSchedule(admin, classId, id)`.
- `assertNoConflicts(client, {classId, periodId, dayOfWeek, startTime, endTime, room, excludeId?, lecturerIds?})` — dipakai juga oleh `setClassLecturers` (dengan `lecturerIds` baru dan setiap slot kelas itu).
- `schedulesForClasses(classIds) → Map<classId, schedule[]>`; `todaySchedule({studentId}|{lecturerId}) → [{classId, courseCode, courseName, classLabel, startTime, endTime, room}]`; `weeklySchedule(lecturerId) → [{dayOfWeek, items[...]}]`.
- Routes: `GET|POST /admin/classes/:id/schedules`, `PUT|DELETE /admin/classes/:id/schedules/:scheduleId` (adminGuard + `loadAdminScope`); `GET /lecturer/schedule`.
- [ ] Test migrasi: dua slot ruang `A101` Senin 08:00–09:40 dan 09:00–10:00 di periode sama → constraint menolak; 09:40–11:20 diterima; periode berbeda diterima; `day_of_week` 7 ditolak; `course_schedules` tidak ada; tabel `announcements`, `academic_events` ada.
- [ ] Test service: `ROOM_CONFLICT` (pesan memuat label kelas lain), `LECTURER_CONFLICT`, `CLASS_GROUP_CONFLICT`; ubah slot ke jam yang beririsan hanya dengan dirinya → 200 (Review Focus 3); `setClassLecturers` dengan dosen yang bentrok → 409, pengampu tidak berubah (Review Focus 2); pelanggaran constraint ruang yang lolos dari pra-cek (simulasi balapan: pra-cek di-mock lolos, insert melanggar `EXCLUDE`) → 409 `ROOM_CONFLICT`, bukan 500 (Review Focus 4); admin prodi MI ke kelas TRPL → 404 + `ACCESS_DENIED`; kelas periode lampau → 400 `PERIOD_CLOSED`; ruang `ab 101 ` disimpan `AB 101`; `GET /student/classes/:id` dan `GET /lecturer/classes/:id` memuat `schedules` dari `class_schedules`; `GET /lecturer/schedule` dikelompokkan per hari.
- [ ] FAIL → migrasi (Up: `CREATE EXTENSION IF NOT EXISTS btree_gist`, `class_schedules` dengan `academic_period_id` salinan + `EXCLUDE USING gist (academic_period_id WITH =, room WITH =, day_of_week WITH =, int4range(menit_mulai, menit_selesai) WITH &&)` memakai kolom menit terhitung atau `tsrange` di tanggal tetap; tabel announcements/events sesuai spec §6.1; `DROP TABLE course_schedules`. Down: kebalikan, `course_schedules` dibuat ulang kosong) → service → PASS; `npm test` hijau; down/up di `sisdik_test`. Checkpoint.

### Task 2: Pengumuman (backend)
**Files:** Create `src/modules/announcements/{service,controller,routes,schema}.js`; Modify `src/app.js`, fixtures (`createAnnouncement(db, {authorId, scope, studyProgramCode?, classId?, audience?, cohortYear?, classGroupId?, title, pinned?, expiresAt?})` → id); Test `tests/db/announcements.db.test.js`.
**Interfaces (Produces):**
- `visibleAnnouncements(user, {page=1, limit=20}) → {items[{id, title, body, scope, targetLabel, authorName, pinned, createdAt, expiresAt}], page, hasMore}` — satu query dengan klausa sasaran per role (spec §6.3).
- `myAnnouncements(user, page)`; `createAnnouncement(user, body)`, `updateAnnouncement(user, id, body)`, `deleteAnnouncement(user, id)`.
- `announcementsForClass(user, classId)` — dipakai detail kelas mahasiswa/dosen.
- Routes: `GET /announcements?page=`, `GET /announcements/mine`, `POST /announcements`, `PUT|DELETE /announcements/:id`, `GET /classes/:classId/announcements` (mahasiswa anggota aktif / dosen pengampu; lainnya 404).
- Izin tulis: admin jurusan → `department`; admin prodi → `study_program` prodinya (+ `cohortYear` / `classGroupId` prodinya); dosen → `class` yang ia ampu. Ubah = pembuat; hapus = pembuat, admin jurusan (semua), admin prodi (prodi / kelas di prodinya).
- [ ] Test visibilitas: mahasiswa TRPL 2025-A melihat jurusan(all/students), TRPL tanpa saringan, TRPL angkatan 2025, rombel TRPL 3A, kelas TRPL301 3A; **tidak** melihat: audience `lecturers`, MI, TRPL angkatan 2024, rombel 3B, kelas yang ia dikeluarkan (Review Focus 1), kedaluwarsa. Dosen melihat jurusan(all/lecturers) + prodi kelas yang ia ampu + kelas ampu; tidak melihat audience `students`. Urutan pin dulu; halaman 2 dengan `hasMore`.
- [ ] Test tulis: admin prodi MI menulis untuk TRPL → 404 + `ACCESS_DENIED`; dosen menulis ke kelas bukan ampuan → 404; dosen menulis `department` → 403; `cohortYear` pada scope `department` → 400; judul 151 karakter → 400; dosen lain mengubah → 404; admin jurusan menghapus milik dosen → 200; audit `ANNOUNCEMENT_*` tanpa isi pengumuman.
- [ ] FAIL → implement → PASS; `npm test` hijau. Checkpoint.

### Task 3: Kalender akademik + `GET /home` (backend)
**Files:** Create `src/modules/calendar/{service,controller,routes,schema}.js`, `src/modules/home/{service,controller,routes}.js`; Modify `src/app.js`, fixtures (`createAcademicEvent(db, {periodId, title, kind, startsOn, endsOn})` → id); Test `tests/db/calendar.db.test.js`, `tests/db/home.db.test.js`.
**Interfaces (Produces):**
- `listEvents({periodId?}) → [{id, periodId, title, kind, startsOn:'YYYY-MM-DD', endsOn, description}]` (default periode aktif, urut `starts_on`); `createEvent/updateEvent/deleteEvent(admin, …)`; `upcomingEvents(limit=4)` = berlangsung hari ini + berikutnya.
- `getHome(user) → {today:'YYYY-MM-DD', todaySchedule[] (mahasiswa/dosen; admin []), announcements[≤5] (admin: `myAnnouncements` 5 terbaru), events[≤4]}`.
- Routes: `GET /academic-events?periodId=` (semua role login), `POST /admin/academic-events`, `PUT|DELETE /admin/academic-events/:id` (admin jurusan; admin prodi 403); `GET /home`.
- [ ] Test kalender: admin prodi POST → 403; `ends_on < starts_on` → 400; `kind` `ujian` → 400; daftar default periode aktif; agenda yang sedang berlangsung ikut di `upcomingEvents`.
- [ ] Test home: mahasiswa TRPL 3A dengan slot di hari ini (fixture memakai `EXTRACT(ISODOW FROM now() AT TIME ZONE 'Asia/Jakarta')`; bila Minggu, test memeriksa daftar kosong) → `todaySchedule` hanya kelasnya, urut jam; pengumuman ≤ 5, sasaran sama dengan `visibleAnnouncements`; admin mendapat `todaySchedule: []`.
- [ ] FAIL → implement → PASS; `npm test` hijau. Checkpoint.

### Task 4: Flutter — jadwal admin & Jadwal Mingguan dosen
**Files:** Create `lib/services/schedule_service.dart`, `lib/features/admin/class_schedule_section.dart`, `lib/features/lecturer/weekly_schedule_screen.dart`; Modify `lib/features/admin/class_detail_screen.dart` (bagian "Jadwal"), `lib/features/lecturer/lecturer_courses_screen.dart` (aksi "Jadwal Mingguan"), `lib/routes/app_router.dart` (`/lecturer/schedule`); Test `test/schedules_test.dart`.
**Interfaces:** `ScheduleService.list(classId)`, `.create(classId, {dayOfWeek, startTime, endTime, room})`, `.update(classId, id, …)`, `.delete(classId, id)`, `.weekly()`; error 409 menampilkan `message` server apa adanya.
- [ ] Test widget: bagian Jadwal menampilkan `Senin · 08:00–09:40 · A101`; sheet tambah (hari dropdown Senin–Sabtu, jam via `showTimePicker` → di test diisi lewat field teks `HH:MM` berkunci `scheduleStart`/`scheduleEnd`, ruang) → panggilan `create` dengan nilai benar; respons 409 → teks *"Ruang A101 sudah dipakai TRPL302 TRPL 3A (Senin 08:00–09:40)."* tampil di sheet, sheet tetap terbuka; jam selesai ≤ mulai → validasi lokal *"Jam selesai harus setelah jam mulai."*; Jadwal Mingguan menampilkan judul hari dan kosong → *"Tidak ada kuliah."*
- [ ] FAIL → implement (sheet sebagai StatefulWidget pemilik controller) → PASS; `flutter analyze && flutter test`. Checkpoint.

### Task 5: Flutter — pengumuman
**Files:** Create `lib/services/announcement_service.dart`, `lib/features/announcements/{announcement_list_screen,announcement_detail_screen,announcement_form_screen,announcement_tile}.dart`; Modify `lib/features/student/course_detail_screen.dart` & `lib/features/lecturer/lecturer_course_detail_screen.dart` (bagian "Pengumuman kelas" + dosen tombol "Buat pengumuman" ber-scope kelas itu), `lib/features/admin/admin_manage_screen.dart` (tile "Pengumuman"), `lib/routes/app_router.dart` (`/announcements`, `/announcements/:id`, `/announcements/new`); Test `test/announcements_test.dart`.
**Interfaces:** `AnnouncementService.list({page})`, `.mine({page})`, `.forClass(classId)`, `.create(body)`, `.update(id, body)`, `.delete(id)`. Form menerima `presetScope` (`class` + `classId` dari detail kelas); pilihan sasaran sesuai peran: admin jurusan (Seluruh jurusan + audience), admin prodi (Prodi / Angkatan / Rombel), dosen (kelas, tetap).
- [ ] Test widget: daftar menampilkan ikon pin di atas, label sasaran (`TRPL · Angkatan 2025`); "Muat lagi" saat `hasMore`; detail merender isi sebagai teks polos (`<b>tebal</b>` tampil literal) dan hanya `https://…` menjadi tautan, `javascript:alert(1)` tidak (Review Focus 5); form admin prodi memilih "Rombel" → dropdown rombel wajib; judul kosong → *"Judul wajib diisi."*; hapus meminta konfirmasi.
- [ ] FAIL → implement → PASS; `flutter analyze && flutter test`. Checkpoint.

### Task 6: Flutter — kalender & Beranda baru
**Files:** Create `lib/services/home_service.dart` (`getHome()`), `lib/services/calendar_service.dart`, `lib/features/calendar/{calendar_screen,calendar_manage_screen}.dart`, `lib/features/home/{today_schedule_card,announcements_card,events_card}.dart`; Modify `lib/features/student/home_screen.dart`, `lib/features/lecturer/lecturer_home_screen.dart`, `lib/features/admin/admin_home_screen.dart` (kartu baru di atas konten lama; konten lama tetap memakai permintaannya sendiri), `lib/features/admin/admin_manage_screen.dart` (tile "Kalender Akademik", hanya admin jurusan), `lib/routes/app_router.dart` (`/calendar`, `/admin/calendar`); Test `test/home_calendar_test.dart`.
**Interfaces:** `HomeService.getHome() → Map` (`todaySchedule`, `announcements`, `events`); `CalendarService.list({periodId})`, `.create/.update/.delete` (admin).
- [ ] Test widget: Beranda mahasiswa menampilkan "Jadwal hari ini" berisi `08:00–09:40 · TRPL301 · A101`, kosong → *"Tidak ada kuliah hari ini."*; kartu Pengumuman (≤ 5, "Lihat semua" → `/announcements`); kartu Agenda menampilkan *"UTS · 12–16 Okt"*; layar Kalender mengelompokkan per bulan dengan label jenis; kelola kalender menolak tanggal selesai < mulai (*"Tanggal selesai tidak boleh sebelum tanggal mulai."*); tile Kalender Akademik tidak tampil untuk admin prodi.
- [ ] FAIL → implement → PASS; `flutter analyze && flutter test`. Checkpoint.

### Task 7: Seed, dokumen, verifikasi
**Files:** Modify `backend-api/db/seeds/demo.sql`, `backend-api/scripts/restore.sh` (hitung `class_schedules`, `announcements`, `academic_events`), `docs/{api-documentation,database-design,security-design,progres}.md`, `README.md` (skenario 10f).
- [ ] Seed idempoten (spec §6.7): jadwal Senin–Jumat semua kelas seed tanpa bentrok (TRPL 3A ada kuliah tiap hari kerja); pengumuman jurusan (pin) dari `ADMKI`, TRPL angkatan 2025 dari `ADMTRPL`, kelas TRPL301 TRPL 3A dari `198502022010012002`; kalender 2026/2027 Ganjil (perkuliahan, UTS, UAS, libur). Dicek dua kali di DB sementara `*_test`.
- [ ] Dokumen: endpoint baru, migrasi 14, baris keamanan (sasaran pengumuman, bentrok jadwal), progres, README 10f (admin isi jadwal → coba bentrok ditolak → dosen buat pengumuman kelas → mahasiswa melihat di Beranda; kalender).
- [ ] `npm test`, `flutter analyze`, `flutter test` PASS.
- [ ] **Tanya pengguna** sebelum `migrate:up && seed` di `sisdik`. Checkpoint — ringkasan + daftar file.
