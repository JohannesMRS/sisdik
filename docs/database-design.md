# SISDIK — Rancangan Database (Draft Awal)

PostgreSQL. Draf ini menjadi dasar file migrasi di `backend-api/db/migrations/`. Prototipe tabel `users(name,email)` dari tahap setup awal **dibuang** dan diganti skema ini.

```sql
CREATE EXTENSION IF NOT EXISTS pgcrypto;  -- gen_random_uuid()

CREATE TYPE user_role AS ENUM ('student', 'lecturer');

CREATE TABLE users (
  id                    UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  identifier            VARCHAR(30) NOT NULL UNIQUE,         -- NIM / NIP
  role                  user_role NOT NULL,
  password_hash         TEXT NOT NULL,                       -- Argon2id
  must_change_password  BOOLEAN NOT NULL DEFAULT TRUE,
  is_active             BOOLEAN NOT NULL DEFAULT TRUE,
  photo_filename        VARCHAR(100),                        -- migrasi 6: nama file acak foto profil
  photo_updated_at      TIMESTAMPTZ,                         -- migrasi 6
  created_at            TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at            TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE students (
  user_id        UUID PRIMARY KEY REFERENCES users(id),
  full_name      VARCHAR(150) NOT NULL,
  study_program_id UUID REFERENCES study_programs(id) ON DELETE RESTRICT, -- migrasi 7 (menggantikan kolom teks migrasi 6)
  gpa            NUMERIC(3,2) NOT NULL DEFAULT 0 CHECK (gpa >= 0 AND gpa <= 4)
);

CREATE TABLE lecturers (
  user_id    UUID PRIMARY KEY REFERENCES users(id),
  full_name  VARCHAR(150) NOT NULL
);

CREATE TABLE courses (
  id        UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  code      VARCHAR(20) NOT NULL UNIQUE,
  name      VARCHAR(150) NOT NULL,
  credits   SMALLINT NOT NULL CHECK (credits BETWEEN 1 AND 6),
  semester  SMALLINT NOT NULL CHECK (semester BETWEEN 1 AND 8)
);

CREATE TABLE course_schedules (
  id           UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  course_id    UUID NOT NULL REFERENCES courses(id) ON DELETE CASCADE,
  day_of_week  SMALLINT NOT NULL CHECK (day_of_week BETWEEN 1 AND 7),  -- 1 = Senin
  start_time   TIME NOT NULL,
  end_time     TIME NOT NULL,
  room         VARCHAR(50),
  CHECK (end_time > start_time)
);

CREATE TABLE student_courses (
  student_id     UUID NOT NULL REFERENCES students(user_id),
  course_id      UUID NOT NULL REFERENCES courses(id),
  academic_term  VARCHAR(20) NOT NULL,            -- contoh: '2025/2026 Ganjil'
  PRIMARY KEY (student_id, course_id)
);

CREATE TABLE lecturer_courses (
  lecturer_id  UUID NOT NULL REFERENCES lecturers(user_id),
  course_id    UUID NOT NULL REFERENCES courses(id),
  PRIMARY KEY (lecturer_id, course_id)
);

CREATE TABLE assignments (
  id           UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  course_id    UUID NOT NULL REFERENCES courses(id),
  created_by   UUID NOT NULL REFERENCES lecturers(user_id),
  title        VARCHAR(200) NOT NULL,
  description  TEXT NOT NULL DEFAULT '',
  deadline     TIMESTAMPTZ NOT NULL,
  created_at   TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at   TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX idx_assignments_course ON assignments(course_id);

CREATE TABLE assignment_submissions (
  id                UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  assignment_id     UUID NOT NULL REFERENCES assignments(id),
  student_id        UUID NOT NULL REFERENCES students(user_id),
  original_filename VARCHAR(255) NOT NULL,
  stored_filename   VARCHAR(100) NOT NULL UNIQUE,   -- UUID + ekstensi
  mime_type         VARCHAR(100) NOT NULL,
  size_bytes        INTEGER NOT NULL CHECK (size_bytes > 0),
  sha256            CHAR(64) NOT NULL,              -- bukti integritas file
  is_latest         BOOLEAN NOT NULL DEFAULT TRUE,
  submitted_at      TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE UNIQUE INDEX uq_submission_latest
  ON assignment_submissions(assignment_id, student_id) WHERE is_latest;

CREATE TABLE password_histories (
  id           UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id      UUID NOT NULL REFERENCES users(id),
  change_type  VARCHAR(20) NOT NULL CHECK (change_type IN ('self_change','forced_change','admin_reset')),
  changed_at   TIMESTAMPTZ NOT NULL DEFAULT now()   -- TIDAK menyimpan password/hash
);

CREATE TABLE sessions (
  id          UUID PRIMARY KEY,                     -- = jti pada JWT
  user_id     UUID NOT NULL REFERENCES users(id),
  created_at  TIMESTAMPTZ NOT NULL DEFAULT now(),
  expires_at  TIMESTAMPTZ NOT NULL,
  revoked_at  TIMESTAMPTZ
);
CREATE INDEX idx_sessions_user ON sessions(user_id);

CREATE TABLE biometric_credentials (
  id            UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id       UUID NOT NULL REFERENCES users(id),
  device_id     VARCHAR(100) NOT NULL,
  token_hash    CHAR(64) NOT NULL,                  -- SHA-256 dari token acak 32 byte
  created_at    TIMESTAMPTZ NOT NULL DEFAULT now(),
  expires_at    TIMESTAMPTZ NOT NULL,
  last_used_at  TIMESTAMPTZ,
  revoked_at    TIMESTAMPTZ
);
CREATE UNIQUE INDEX uq_biometric_active
  ON biometric_credentials(user_id, device_id) WHERE revoked_at IS NULL;

CREATE TABLE password_reset_requests (
  id            UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id       UUID NOT NULL REFERENCES users(id),
  status        VARCHAR(10) NOT NULL DEFAULT 'pending' CHECK (status IN ('pending','done')),
  requested_at  TIMESTAMPTZ NOT NULL DEFAULT now(),
  handled_at    TIMESTAMPTZ
);

CREATE TABLE audit_logs (
  id           BIGSERIAL PRIMARY KEY,
  user_id      UUID REFERENCES users(id),           -- boleh NULL (login gagal)
  action       VARCHAR(50) NOT NULL,
  entity_type  VARCHAR(50),
  entity_id    VARCHAR(100),
  ip_address   VARCHAR(45),
  metadata     JSONB,
  created_at   TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX idx_audit_user_time ON audit_logs(user_id, created_at DESC);

CREATE TABLE face_credentials (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  embedding BYTEA NOT NULL,
  model_version VARCHAR(50) NOT NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  revoked_at TIMESTAMPTZ
);
CREATE INDEX idx_face_credentials_user ON face_credentials(user_id);
```

Kolom `face_credentials.embedding` pada MVP Phase 5B menyimpan arsip NPZ berisi lima vektor ciri SFace (5×128 float32, model `opencv-yunet-sface-v3`), bukan file selfie atau crop wajah. Template LBPH lama (`opencv-lbph-*`) tidak kompatibel dan pengguna harus mendaftar ulang. Foto upload diproses sementara dan tidak disimpan sebagai file.

Migrasi 6 (`6_profile_photos.sql`):
- `users.photo_filename` dan `users.photo_updated_at` menyimpan nama file acak foto profil di `backend-api/uploads/profile-photos/` (JPEG 512×512 tanpa metadata), bukan isi foto. Foto hanya bisa diakses pemiliknya lewat `GET /me/photo`; ikut ter-backup karena `backup.sh` mengarsip `uploads/`.
- `students_study_program_check` membatasi `study_program` ke 4 prodi. **Digantikan migrasi 7.**

Migrasi 7 (`7_admin_role.sql`):
- Enum `user_role` + `'admin'`; tabel `admins (user_id PK → users ON DELETE CASCADE, full_name VARCHAR(150))`.
- Tabel `study_programs (id UUID, code VARCHAR(10) UNIQUE, name VARCHAR(100) UNIQUE, created_at, updated_at)`, diisi `MI`, `TK`, `TRPL`, `TRMG`.
- `students.study_program` (teks + CHECK) diganti `students.study_program_id` (FK `ON DELETE RESTRICT`, boleh NULL); data lama dipindah berdasarkan nama.
- `courses.study_program_id` (FK `ON DELETE RESTRICT`, NULL = MK Umum untuk semua prodi).
- Down: kolom teks + CHECK dikembalikan (prodi di luar 4 asli → NULL); nilai enum `admin` tidak bisa dihapus PostgreSQL.

Migrasi 8 (`8_academic_structure.sql`, Fase 1A):
- `departments (id, code UNIQUE, name)`, diisi `KI` — Teknik Komputer dan Informatika. `study_programs` + `department_id` (FK), `degree_level` (`D3|D4`), `max_semester`; `TRMG` diganti `TMG` — Teknologi Multimedia Grafis.
- `academic_periods (id, start_year, term ganjil|genap, starts_on, ends_on, is_active)`; UNIQUE (`start_year`, `term`), indeks unik parsial agar hanya satu `is_active`.
- `class_groups` (rombel): `study_program_id`, `cohort_year`, `section` (`^[A-Z]{1,3}$`), `advisor_lecturer_id` (dosen wali, boleh NULL); UNIQUE per prodi+angkatan+kelas.
- `students` + `cohort_year`, `class_group_id` (FK), `status` (`aktif|cuti|lulus|keluar`), `semester_adjustment`. Semester tidak disimpan; dihitung dari periode aktif.
- `admins` + `scope` (`department|study_program`), `department_id`, `study_program_id`; CHECK `admins_scope_target_check` memastikan target sesuai cakupan.
- `lecturers` + `department_id`. `lecturer_positions (lecturer_id, position kajur|sekjur|kaprodi|kalab, department_id|study_program_id, starts_on, ends_on)`; indeks unik parsial `uq_active_position` = satu pemegang aktif per jabatan per cakupan.
- Down tersedia (kolom/tabel baru dihapus, TMG → TRMG).

Migrasi 9 (`9_classes.sql`, Fase 1B):
- `classes (id, course_id, class_group_id, academic_period_id, created_at)`, semua FK `ON DELETE RESTRICT`; UNIQUE (`course_id`, `class_group_id`, `academic_period_id`). Kelas = MK × rombel × periode.
- `class_lecturers (class_id, lecturer_id, is_coordinator)`, PK (`class_id`, `lecturer_id`); indeks unik parsial `uq_class_coordinator` = tepat satu koordinator per kelas (team teaching).
- `class_members (class_id, student_id, source rombel|manual, added_at, removed_at)`; `removed_at` = dikeluarkan tanpa menghapus riwayat pengumpulan.
- `assignments` + `class_id` (FK) dan lampiran soal opsional `attachment_original_filename`, `attachment_stored_filename` (nama acak di `uploads/assignment-attachments/`), `attachment_mime_type`, `attachment_size_bytes`, `attachment_sha256`; CHECK `assignments_attachment_complete` = kelima kolom terisi semua atau kosong semua.

Migrasi 10 (`10_drop_legacy_enrollments.sql`, Fase 1B):
- Menghapus `student_courses`, `lecturer_courses`, dan `assignments.course_id`; `assignments.class_id` menjadi NOT NULL. Migrasi sengaja gagal bila masih ada tugas tanpa `class_id` (DB demo lama harus dikosongkan dan di-seed ulang).
- Down membuat ulang tabel/kolom lama (tanpa data).

Migrasi 11 (`11_class_activity.sql`, Fase 2A):
- `classes.meeting_url VARCHAR(500)` (CHECK diawali `https://`), link pertemuan daring per kelas.
- `assignment_submissions.answer_text TEXT` (≤ 20.000 karakter); kolom file menjadi opsional dengan CHECK `submission_file_complete` (kelima kolom terisi semua atau kosong semua) dan `submission_has_content` (ada teks tidak kosong atau file). Pengumpulan baru hanya sekali: insert tanpa mematikan `is_latest` kiriman lama sehingga indeks unik `uq_submission_latest` menolak kiriman kedua.
- `assignment_grades (assignment_id, student_id PK, submission_id NULL, score NUMERIC(4,1) 0–100, comment VARCHAR(2000), graded_by, graded_at)`; `submission_id` NULL = dinilai tanpa kiriman (setelah deadline).
- Down: tabel nilai dihapus, kiriman teks saja dihapus, kolom file dikembalikan NOT NULL.

Migrasi 12 (`12_attendance.sql`, Fase 2B):
- `attendance_sessions (id, class_id, meeting_number 1–32, code_hash CHAR(64), code_plain CHAR(6) NULL, require_face, opened_by, opened_at, closes_at, closed_at)`; UNIQUE `(class_id, meeting_number)` dan indeks unik parsial `uq_attendance_open_session (class_id) WHERE closed_at IS NULL` (satu sesi terbuka per kelas). `code_plain` dikosongkan saat sesi ditutup.
- `attendance_records (session_id, student_id PK, status hadir|izin|sakit|alpa, method code|code_face|manual, recorded_at, updated_by, updated_at)`; tidak ada baris = belum mengisi (sesi terbuka) atau alpa (sesi tertutup).
- `attendance_attempts (session_id, student_id PK, attempts)` — penghitung kode salah, batas 5.
- Down: ketiga tabel dihapus.

Migrasi 13 (`13_grades.sql`, Fase 3):
- `grade_batches (kind class|import, class_id, study_program_id, academic_period_id, status draft|submitted|approved|returned, submitted_by/at, reviewed_by/at, review_note, created_by)`; CHECK `kind='class'` ⇔ `class_id` terisi, indeks unik parsial `uq_grade_batch_class` (satu batch per kelas).
- `course_grades (batch_id ON DELETE CASCADE, student_id, course_id, academic_period_id, score NUMERIC(4,1) 0–100 NULL, letter, points, source class|import, updated_by)`; UNIQUE (`student_id`, `course_id`, `academic_period_id`); CHECK `course_grade_letter_points` (huruf ↔ bobot) dan `course_grade_score_letter` (huruf sesuai angka bila ada).
- `grade_revisions (course_grade_id, old/new score & letter, reason, requested_by, status pending|approved|rejected, decided_by/at, decision_note)`; indeks unik parsial = satu revisi `pending` per nilai.
- `students.gpa` dihapus (IPK dihitung dari nilai yang disahkan). Down mengembalikan kolom beserta CHECK-nya (tanpa data).

Migrasi 14 (`14_schedules_announcements_calendar.sql`, Fase 4A):
- Ekstensi `btree_gist`. `class_schedules (class_id ON DELETE CASCADE, academic_period_id salinan periode kelas, day_of_week 1–6, start_time ≥ 06:00, end_time ≤ 22:00, room VARCHAR(30) huruf besar)`; *exclusion constraint* `class_schedules_room_conflict` menolak ruang sama + hari sama + rentang menit `[mulai, selesai)` beririsan dalam satu periode. Bentrok dosen & rombel dicek di service.
- `course_schedules` (per MK, tidak pernah diisi dari aplikasi) dihapus; Down membuatnya ulang kosong.
- `announcements (author_id, scope department|study_program|class, department_id/study_program_id/class_id, audience all|students|lecturers, cohort_year, class_group_id, title ≤ 150, body ≤ 5000, pinned, expires_at)`; CHECK `announcements_target_check` memaku kolom sasaran sesuai scope (kelas selalu `audience='all'`, angkatan/rombel hanya untuk prodi dan tidak keduanya).
- `academic_events (academic_period_id, title, kind kuliah|uts|uas|libur|lainnya, starts_on, ends_on ≥ starts_on, description, created_by)`.

Migrasi 15 (`15_profile_activity.sql`, Fase 4B):
- `students`, `lecturers`, `admins`: `gender CHAR(1) CHECK (L|P)`, `bio VARCHAR(300)`, `email VARCHAR(120)` (tidak unik: email keluarga bisa dipakai bersama), `phone VARCHAR(20)` (format `62…`).
- `lecturers`: `academic_title_prefix VARCHAR(30)`, `academic_title_suffix VARCHAR(60)`; `full_name` berisi nama tanpa gelar.
- Indeks `idx_audit_action_time (action, created_at DESC)` dan parsial `idx_audit_ip_time (ip_address, created_at DESC) WHERE action = 'LOGIN_FAILED'` untuk log aktivitas & peringatan keamanan (tanpa tabel peringatan; dihitung saat dibaca).

Skema awal di atas (`student_courses`, `lecturer_courses`, `assignments.course_id`) adalah riwayat Phase 1–6; sejak migrasi 10 keanggotaan dan pengampu kelas memakai `class_members` dan `class_lecturers`.

## Catatan
- `users.identifier` adalah NIM (student) atau NIP (lecturer); profil tampil dengan join ke `students`/`lecturers`.
- Kolom role-spesifik tidak dipaku di `users` agar mudah diperluas.
- Semua waktu `TIMESTAMPTZ`. Trigger `updated_at` opsional (boleh di-set dari aplikasi).
- Seed data demo: minimal 2 mahasiswa, 1 dosen, 3 mata kuliah, jadwal, relasi, 2 tugas, ditaruh di `backend-api/db/seeds/demo.sql`.

---

## Migrasi

Skema di atas hanya **rancangan**. Yang dijalankan adalah file migrasi di `backend-api/db/migrations/`. Setelah file migrasi dibuat dan dijalankan, **migrasi menjadi sumber kebenaran skema**, dan dokumen ini wajib diperbarui agar tetap sinkron.

### Persiapan
1. Buat database kosong (migrasi membuat tabel, bukan databasenya):
   ```bash
   psql -U postgres -c "CREATE DATABASE sisdik;"
   psql -U postgres -c "CREATE DATABASE sisdik_test;"
   ```
   Extension `pgcrypto` dibuat oleh migrasi pertama (`CREATE EXTENSION IF NOT EXISTS pgcrypto`).
2. Instal tool:
   ```bash
   cd backend-api
   npm install node-pg-migrate pg dotenv
   ```
3. Tambahkan `DATABASE_URL` di `backend-api/.env` dan contoh nilainya di `.env.example`:
   ```env
   DATABASE_URL=postgres://postgres:PASSWORD@localhost:5432/sisdik
   ```
   - `node-pg-migrate` membaca satu variabel `DATABASE_URL`, jadi `config/db.js` aplikasi juga memakai variabel yang sama (`new Pool({ connectionString: process.env.DATABASE_URL })`) agar tidak ada dua sumber konfigurasi.
   - Karakter khusus pada password (`@`, `#`, `/`) harus di-URL-encode.
   - Jika `DATABASE_URL` tidak terbaca dari `.env`, cek `npx node-pg-migrate --help` untuk opsi path `.env` pada versi yang terpasang.
4. Buat folder:
   ```bash
   mkdir -p db/migrations db/seeds
   ```

### Script `package.json`
```json
"scripts": {
  "migrate": "node-pg-migrate --migrations-dir db/migrations --migration-file-language sql",
  "migrate:up": "npm run migrate -- up",
  "migrate:down": "npm run migrate -- down",
  "migrate:create": "npm run migrate -- create"
}
```

### Format file migrasi
Buat file dengan `npm run migrate:create -- nama_migrasi`. Hasilnya berawalan timestamp, isinya dipisah dua penanda komentar:

```sql
-- Up Migration
CREATE TABLE contoh (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid()
);

-- Down Migration
DROP TABLE IF EXISTS contoh;
```

Bagian **Down** harus membalik Up dengan urutan terbalik (tabel yang bergantung pada tabel lain dihapus lebih dulu, tipe `ENUM` dihapus setelah tabel yang memakainya).

### Pembagian file migrasi awal
| Urutan | Nama (saran) | Isi |
|---|---|---|
| 1 | `init_users_and_profiles` | extension, enum `user_role`, `users`, `students`, `lecturers` |
| 2 | `courses_and_relations` | `courses`, `course_schedules`, `student_courses`, `lecturer_courses` |
| 3 | `assignments_and_submissions` | `assignments`, `assignment_submissions` (termasuk index parsial) |
| 4 | `security_and_audit_tables` | `sessions`, `biometric_credentials`, `password_histories`, `password_reset_requests`, `audit_logs` |

Perubahan skema di fase berikutnya = **file migrasi baru**, bukan mengedit file lama.

### Perintah dan verifikasi
```bash
npm run migrate:up                          # jalankan semua migrasi yang belum jalan
npm run migrate:down                        # turun satu migrasi (ulangi untuk menurunkan semuanya)
psql -U postgres -d sisdik -c "\dt"         # semua tabel + tabel pgmigrations
```
Tabel `pgmigrations` dibuat tool untuk mencatat migrasi yang sudah jalan. Jangan dihapus atau diedit manual.

Uji bolak-balik sebelum lanjut: `migrate:down` sampai habis, lalu `migrate:up` lagi, harus bersih tanpa error.

Database test dimigrasi dengan menimpa variabel saat menjalankan:
```bash
DATABASE_URL=postgres://postgres:PASSWORD@localhost:5432/sisdik_test npm run migrate:up
```

### Aturan main
1. **Jangan mengedit file migrasi yang sudah dijalankan.** Kalau salah atau skema perlu berubah, buat file migrasi baru. Pengecualian: selama masih Phase 1 dan belum ada data berharga, boleh `migrate:down` sampai habis, edit file, lalu `up` lagi.
2. **Jangan mengubah struktur tabel langsung lewat `psql` atau GUI.** Semua perubahan skema lewat file migrasi supaya bisa direproduksi.
3. **Seed data bukan migrasi.** Data demo (mata kuliah, jadwal, tugas) ada di `db/seeds/demo.sql` dan dijalankan terpisah. Akun user dibuat lewat script `create-user` karena butuh hash Argon2id.
4. Setiap migrasi harus punya bagian Down yang berfungsi.
5. Setelah migrasi berubah, perbarui bagian skema dan catatan di dokumen ini.