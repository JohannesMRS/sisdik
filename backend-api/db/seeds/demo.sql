-- Struktur akademik demo Fase 1A + kelas & tugas Fase 1B. Dijalankan oleh `npm run seed` (scripts/seed.js) setelah akun dibuat.
-- Akun demo (password awal = identifier, wajib ganti saat login pertama):
--   Admin jurusan ADMKI, admin prodi ADMTRPL & ADMMI,
--   dosen 198001012005011001 (Kajur), 198502022010012002 (Kaprodi TRPL, dosen wali TRPL 2025-A),
--   199003032015041003, 199204042018032004; mahasiswa TRPL 2505101001–005 & 2405101001–002, MI 2502101001–003.

-- Periode: 2026/2027 Ganjil aktif.
INSERT INTO academic_periods (start_year, term, starts_on, ends_on, is_active) VALUES
  (2026, 'ganjil', '2026-08-01', '2027-01-31', false),
  (2026, 'genap', '2027-02-01', '2027-07-31', false)
ON CONFLICT (start_year, term) DO NOTHING;
UPDATE academic_periods SET is_active = false WHERE is_active AND NOT (start_year = 2026 AND term = 'ganjil');
UPDATE academic_periods SET is_active = true WHERE start_year = 2026 AND term = 'ganjil';

-- Jabatan dosen.
INSERT INTO lecturer_positions (lecturer_id, position, department_id)
SELECT u.id, 'kajur', d.id FROM users u CROSS JOIN departments d
WHERE u.identifier = '198001012005011001' AND d.code = 'KI'
ON CONFLICT DO NOTHING;
INSERT INTO lecturer_positions (lecturer_id, position, study_program_id)
SELECT u.id, 'kaprodi', sp.id FROM users u CROSS JOIN study_programs sp
WHERE u.identifier = '198502022010012002' AND sp.code = 'TRPL'
ON CONFLICT DO NOTHING;

-- Dosen wali TRPL 2025-A.
UPDATE class_groups cg SET advisor_lecturer_id = u.id
FROM users u, study_programs sp
WHERE u.identifier = '198502022010012002' AND sp.id = cg.study_program_id AND sp.code = 'TRPL'
  AND cg.cohort_year = 2025 AND cg.section = 'A' AND cg.advisor_lecturer_id IS NULL;

-- MK kurikulum (semester sesuai paket).
INSERT INTO courses (code, name, credits, semester, study_program_id)
SELECT c.code, c.name, c.credits, c.semester, sp.id
FROM (VALUES
  ('TRPL101', 'Pemrograman Dasar', 3, 1, 'TRPL'),
  ('TRPL301', 'Algoritma dan Struktur Data', 3, 3, 'TRPL'),
  ('TRPL302', 'Pengembangan Aplikasi Mobile', 3, 3, 'TRPL'),
  ('TRPL501', 'Rekayasa Perangkat Lunak', 3, 5, 'TRPL'),
  ('MI301', 'Basis Data', 3, 3, 'MI'),
  ('MI302', 'Pemrograman Web', 3, 3, 'MI')
) AS c(code, name, credits, semester, program)
JOIN study_programs sp ON sp.code = c.program
ON CONFLICT (code) DO NOTHING;
INSERT INTO courses (code, name, credits, semester, study_program_id) VALUES
  ('UMM301', 'Bahasa Inggris Teknik', 2, 3, NULL)
ON CONFLICT (code) DO NOTHING;

-- Kelas periode aktif (Fase 1B): MK × rombel, dosen pengampu + koordinator, anggota = mahasiswa aktif rombel.
-- semester rombel 2025 = 3 dan 2024 = 5 pada 2026/2027 Ganjil.
INSERT INTO classes (course_id, class_group_id, academic_period_id)
SELECT c.id, cg.id, ap.id
FROM (VALUES
  ('TRPL301', 'TRPL', 2025, 'A'), ('TRPL302', 'TRPL', 2025, 'A'), ('UMM301', 'TRPL', 2025, 'A'),
  ('TRPL301', 'TRPL', 2025, 'B'),
  ('MI301', 'MI', 2025, 'A'), ('MI302', 'MI', 2025, 'A')
) AS k(code, program, cohort, section)
JOIN courses c ON c.code = k.code
JOIN study_programs sp ON sp.code = k.program
JOIN class_groups cg ON cg.study_program_id = sp.id AND cg.cohort_year = k.cohort AND cg.section = k.section
JOIN academic_periods ap ON ap.is_active
ON CONFLICT (course_id, class_group_id, academic_period_id) DO NOTHING;

INSERT INTO class_lecturers (class_id, lecturer_id, is_coordinator)
SELECT k.id, u.id, t.coordinator
FROM (VALUES
  ('TRPL301', 'TRPL', 'A', '198502022010012002', true), ('TRPL301', 'TRPL', 'A', '199003032015041003', false),
  ('TRPL302', 'TRPL', 'A', '198502022010012002', true),
  ('UMM301', 'TRPL', 'A', '199204042018032004', true),
  ('TRPL301', 'TRPL', 'B', '198502022010012002', true),
  ('MI301', 'MI', 'A', '199003032015041003', true),
  ('MI302', 'MI', 'A', '199003032015041003', true)
) AS t(code, program, section, nip, coordinator)
JOIN courses c ON c.code = t.code
JOIN study_programs sp ON sp.code = t.program
JOIN class_groups cg ON cg.study_program_id = sp.id AND cg.cohort_year = 2025 AND cg.section = t.section
JOIN academic_periods ap ON ap.is_active
JOIN classes k ON k.course_id = c.id AND k.class_group_id = cg.id AND k.academic_period_id = ap.id
JOIN users u ON u.identifier = t.nip
ON CONFLICT (class_id, lecturer_id) DO NOTHING;

INSERT INTO class_members (class_id, student_id, source)
SELECT k.id, s.user_id, 'rombel'
FROM classes k
JOIN academic_periods ap ON ap.id = k.academic_period_id AND ap.is_active
JOIN students s ON s.class_group_id = k.class_group_id AND s.status = 'aktif'
ON CONFLICT (class_id, student_id) DO NOTHING;

-- Tugas contoh dengan soal essay (deadline relatif hari seed dijalankan). Lampiran tidak di-seed.
INSERT INTO assignments (class_id, created_by, title, description, deadline)
SELECT k.id, u.id, a.title, a.description, now() + a.days * interval '1 day'
FROM (VALUES
  ('TRPL302', 'Tugas 1: Layout Mobile',
   E'Rancang dan buat tampilan halaman login dan beranda aplikasi mobile.\n\n1. Gunakan minimal dua jenis layout (Column/Row, Stack, atau ListView).\n2. Jelaskan alasan pemilihan layout tersebut dalam 1–2 paragraf.\n3. Kumpulkan laporan (PDF/DOCX) berisi tangkapan layar dan penjelasan.',
   7),
  ('TRPL301', 'Essay: Stack dan Queue',
   E'Jawab pertanyaan berikut dalam bentuk essay.\n\n1. Jelaskan perbedaan stack dan queue beserta contoh penggunaannya di dunia nyata.\n2. Bagaimana kompleksitas waktu operasi push/pop dan enqueue/dequeue?\n3. Implementasikan stack dengan array dan sertakan potongan kodenya.',
   14)
) AS a(code, title, description, days)
JOIN courses c ON c.code = a.code
JOIN study_programs sp ON sp.code = 'TRPL'
JOIN class_groups cg ON cg.study_program_id = sp.id AND cg.cohort_year = 2025 AND cg.section = 'A'
JOIN academic_periods ap ON ap.is_active
JOIN classes k ON k.course_id = c.id AND k.class_group_id = cg.id AND k.academic_period_id = ap.id
JOIN users u ON u.identifier = '198502022010012002'
WHERE NOT EXISTS (SELECT 1 FROM assignments x WHERE x.class_id = k.id AND x.title = a.title);

-- Fase 2A: link pertemuan TRPL301 TRPL 3A, satu jawaban teks dari 2505101002, dan nilainya.
UPDATE classes k SET meeting_url = 'https://meet.google.com/sis-dikx-trp'
FROM courses c, class_groups cg, study_programs sp, academic_periods ap
WHERE k.course_id = c.id AND c.code = 'TRPL301' AND k.class_group_id = cg.id AND cg.study_program_id = sp.id
  AND sp.code = 'TRPL' AND cg.cohort_year = 2025 AND cg.section = 'A' AND k.academic_period_id = ap.id AND ap.is_active
  AND k.meeting_url IS NULL;

INSERT INTO assignment_submissions (assignment_id, student_id, answer_text, is_latest)
SELECT a.id, u.id,
  E'1. Stack bersifat LIFO (terakhir masuk, pertama keluar), contohnya tombol undo. Queue bersifat FIFO, contohnya antrean cetak.\n\n2. push/pop dan enqueue/dequeue sama-sama O(1).\n\n3. Stack dengan array: simpan indeks top, push menaikkan top lalu mengisi elemen, pop mengambil elemen lalu menurunkan top.',
  true
FROM assignments a
JOIN users u ON u.identifier = '2505101002'
WHERE a.title = 'Essay: Stack dan Queue'
  AND NOT EXISTS (SELECT 1 FROM assignment_submissions s WHERE s.assignment_id = a.id AND s.student_id = u.id);

INSERT INTO assignment_grades (assignment_id, student_id, submission_id, score, comment, graded_by)
SELECT s.assignment_id, s.student_id, s.id, 87.5, 'Penjelasan jelas. Tambahkan potongan kode pada nomor 3.', l.id
FROM assignment_submissions s
JOIN assignments a ON a.id = s.assignment_id AND a.title = 'Essay: Stack dan Queue'
JOIN users st ON st.id = s.student_id AND st.identifier = '2505101002'
JOIN users l ON l.identifier = '198502022010012002'
ON CONFLICT (assignment_id, student_id) DO NOTHING;

-- Fase 2B: dua sesi presensi tertutup TRPL301 TRPL 3A (pertemuan 1–2) agar rekap langsung terlihat.
-- Kode sesi lama tidak disimpan (code_plain NULL); hash diisi nilai acak yang tidak bisa dipakai.
INSERT INTO attendance_sessions (class_id, meeting_number, code_hash, require_face, opened_by, opened_at, closes_at, closed_at)
SELECT k.id, m.n, encode(sha256(convert_to(gen_random_uuid()::text, 'UTF8')), 'hex'), false, l.id,
  now() - (m.days || ' days')::interval,
  now() - (m.days || ' days')::interval + interval '15 minutes',
  now() - (m.days || ' days')::interval + interval '15 minutes'
FROM classes k
JOIN courses c ON c.id = k.course_id AND c.code = 'TRPL301'
JOIN class_groups cg ON cg.id = k.class_group_id AND cg.cohort_year = 2025 AND cg.section = 'A'
JOIN study_programs sp ON sp.id = cg.study_program_id AND sp.code = 'TRPL'
JOIN academic_periods ap ON ap.id = k.academic_period_id AND ap.is_active
JOIN users l ON l.identifier = '198502022010012002'
CROSS JOIN (VALUES (1, 14), (2, 7)) AS m(n, days)
ON CONFLICT (class_id, meeting_number) DO NOTHING;

-- Pertemuan 1: 001 hadir, 002 hadir, 003 izin. Pertemuan 2: 001 hadir, 002 sakit, 003 tanpa catatan (= alpa).
INSERT INTO attendance_records (session_id, student_id, status, method, recorded_at, updated_by)
SELECT s.id, st.id, r.status, r.method, s.opened_at + interval '3 minutes',
  CASE WHEN r.method = 'manual' THEN s.opened_by END
FROM (VALUES
  (1, '2505101001', 'hadir', 'code'), (1, '2505101002', 'hadir', 'code'), (1, '2505101003', 'izin', 'manual'),
  (2, '2505101001', 'hadir', 'code'), (2, '2505101002', 'sakit', 'manual')
) AS r(meeting, nim, status, method)
JOIN users st ON st.identifier = r.nim
JOIN attendance_sessions s ON s.meeting_number = r.meeting
JOIN classes k ON k.id = s.class_id
JOIN courses c ON c.id = k.course_id AND c.code = 'TRPL301'
JOIN class_groups cg ON cg.id = k.class_group_id AND cg.cohort_year = 2025 AND cg.section = 'A'
JOIN study_programs sp ON sp.id = cg.study_program_id AND sp.code = 'TRPL'
JOIN academic_periods ap ON ap.id = k.academic_period_id AND ap.is_active
JOIN class_members cm ON cm.class_id = k.id AND cm.student_id = st.id
ON CONFLICT (session_id, student_id) DO NOTHING;

-- Fase 3: periode lama (nonaktif) untuk riwayat nilai angkatan 2024.
INSERT INTO academic_periods (start_year, term, starts_on, ends_on, is_active) VALUES
  (2024, 'ganjil', '2024-08-01', '2025-01-31', false),
  (2024, 'genap', '2025-02-01', '2025-07-31', false),
  (2025, 'ganjil', '2025-08-01', '2026-01-31', false),
  (2025, 'genap', '2026-02-01', '2026-07-31', false)
ON CONFLICT (start_year, term) DO NOTHING;

-- MK kurikulum TRPL semester 1–4 yang dipakai riwayat.
INSERT INTO courses (code, name, credits, semester, study_program_id)
SELECT c.code, c.name, c.credits, c.semester, sp.id
FROM (VALUES
  ('TRPL102', 'Matematika Diskrit', 2, 1),
  ('TRPL201', 'Pemrograman Berorientasi Objek', 3, 2),
  ('TRPL202', 'Sistem Basis Data', 3, 2),
  ('TRPL401', 'Pemrograman Web Lanjut', 3, 4),
  ('TRPL402', 'Analisis dan Desain Sistem', 2, 4)
) AS c(code, name, credits, semester)
JOIN study_programs sp ON sp.code = 'TRPL'
ON CONFLICT (code) DO NOTHING;

-- Satu batch impor per periode lama, sudah disahkan Kaprodi TRPL.
INSERT INTO grade_batches (kind, study_program_id, academic_period_id, status, submitted_by, submitted_at,
  reviewed_by, reviewed_at, created_by)
SELECT 'import', sp.id, ap.id, 'approved', adm.id, now(), kp.id, now(), adm.id
FROM academic_periods ap
JOIN study_programs sp ON sp.code = 'TRPL'
JOIN users adm ON adm.identifier = 'ADMTRPL'
JOIN users kp ON kp.identifier = '198502022010012002'
WHERE ap.start_year IN (2024, 2025) AND NOT ap.is_active
  AND NOT EXISTS (SELECT 1 FROM grade_batches b WHERE b.kind = 'import'
    AND b.academic_period_id = ap.id AND b.study_program_id = sp.id);

-- Riwayat semester 1–4 untuk 2405101001–002 (TRPL101 diulang oleh 002 di semester 3).
INSERT INTO course_grades (batch_id, student_id, course_id, academic_period_id, score, letter, points, source, updated_by)
SELECT b.id, st.id, c.id, ap.id, g.score,
  CASE WHEN g.score >= 81 THEN 'A' WHEN g.score >= 71 THEN 'B' WHEN g.score >= 61 THEN 'C' WHEN g.score >= 41 THEN 'D' ELSE 'E' END,
  CASE WHEN g.score >= 81 THEN 4 WHEN g.score >= 71 THEN 3 WHEN g.score >= 61 THEN 2 WHEN g.score >= 41 THEN 1 ELSE 0 END,
  'import', b.created_by
FROM (VALUES
  ('2405101001', 'TRPL101', 2024, 'ganjil', 85.0), ('2405101001', 'TRPL102', 2024, 'ganjil', 78.5),
  ('2405101001', 'TRPL201', 2024, 'genap', 82.0), ('2405101001', 'TRPL202', 2024, 'genap', 74.0),
  ('2405101001', 'TRPL301', 2025, 'ganjil', 88.0), ('2405101001', 'TRPL302', 2025, 'ganjil', 80.0),
  ('2405101001', 'TRPL401', 2025, 'genap', 76.5), ('2405101001', 'TRPL402', 2025, 'genap', 83.0),
  ('2405101002', 'TRPL101', 2024, 'ganjil', 55.0), ('2405101002', 'TRPL102', 2024, 'ganjil', 70.0),
  ('2405101002', 'TRPL201', 2024, 'genap', 72.5), ('2405101002', 'TRPL202', 2024, 'genap', 66.0),
  ('2405101002', 'TRPL101', 2025, 'ganjil', 79.0), ('2405101002', 'TRPL301', 2025, 'ganjil', 71.0),
  ('2405101002', 'TRPL302', 2025, 'ganjil', 84.0), ('2405101002', 'TRPL401', 2025, 'genap', 68.5),
  ('2405101002', 'TRPL402', 2025, 'genap', 77.0)
) AS g(nim, code, year, term, score)
JOIN users st ON st.identifier = g.nim
JOIN courses c ON c.code = g.code
JOIN academic_periods ap ON ap.start_year = g.year AND ap.term = g.term
JOIN study_programs sp ON sp.code = 'TRPL'
JOIN grade_batches b ON b.kind = 'import' AND b.academic_period_id = ap.id AND b.study_program_id = sp.id
ON CONFLICT (student_id, course_id, academic_period_id) DO NOTHING;

-- Nilai akhir kelas periode aktif: TRPL301 TRPL 3A draft sebagian, TRPL301 TRPL 3B diajukan ke Kaprodi.
INSERT INTO grade_batches (kind, class_id, study_program_id, academic_period_id, status, submitted_by, submitted_at, created_by)
SELECT 'class', k.id, sp.id, ap.id, t.status,
  CASE WHEN t.status = 'submitted' THEN l.id END, CASE WHEN t.status = 'submitted' THEN now() END, l.id
FROM (VALUES ('A', 'draft'), ('B', 'submitted')) AS t(section, status)
JOIN courses c ON c.code = 'TRPL301'
JOIN study_programs sp ON sp.code = 'TRPL'
JOIN class_groups cg ON cg.study_program_id = sp.id AND cg.cohort_year = 2025 AND cg.section = t.section
JOIN academic_periods ap ON ap.is_active
JOIN classes k ON k.course_id = c.id AND k.class_group_id = cg.id AND k.academic_period_id = ap.id
JOIN users l ON l.identifier = '198502022010012002'
ON CONFLICT (class_id) WHERE class_id IS NOT NULL DO NOTHING;

INSERT INTO course_grades (batch_id, student_id, course_id, academic_period_id, score, letter, points, source, updated_by)
SELECT b.id, st.id, k.course_id, k.academic_period_id, g.score,
  CASE WHEN g.score >= 81 THEN 'A' WHEN g.score >= 71 THEN 'B' WHEN g.score >= 61 THEN 'C' WHEN g.score >= 41 THEN 'D' ELSE 'E' END,
  CASE WHEN g.score >= 81 THEN 4 WHEN g.score >= 71 THEN 3 WHEN g.score >= 61 THEN 2 WHEN g.score >= 41 THEN 1 ELSE 0 END,
  'class', b.created_by
FROM (VALUES ('2505101001', 86.0), ('2505101002', 78.5), ('2505101004', 81.0), ('2505101005', 69.5)) AS g(nim, score)
JOIN users st ON st.identifier = g.nim
JOIN class_members cm ON cm.student_id = st.id
JOIN classes k ON k.id = cm.class_id
JOIN courses c ON c.id = k.course_id AND c.code = 'TRPL301'
JOIN academic_periods ap ON ap.id = k.academic_period_id AND ap.is_active
JOIN grade_batches b ON b.class_id = k.id
ON CONFLICT (student_id, course_id, academic_period_id) DO NOTHING;

-- Fase 4A: jadwal kelas periode aktif (Senin–Jumat, tanpa bentrok ruang/dosen/rombel; TRPL 3A kuliah tiap hari kerja).
INSERT INTO class_schedules (class_id, academic_period_id, day_of_week, start_time, end_time, room)
SELECT k.id, k.academic_period_id, j.dow, j.start_time::time, j.end_time::time, j.room
FROM (VALUES
  ('TRPL301', 'TRPL', 'A', 1, '08:00', '09:40', 'A101'),
  ('TRPL302', 'TRPL', 'A', 2, '08:00', '10:30', 'LAB1'),
  ('UMM301',  'TRPL', 'A', 3, '10:00', '11:40', 'B201'),
  ('TRPL301', 'TRPL', 'A', 4, '13:00', '14:40', 'A101'),
  ('TRPL302', 'TRPL', 'A', 5, '08:00', '09:40', 'LAB1'),
  ('TRPL301', 'TRPL', 'B', 1, '10:00', '11:40', 'A101'),
  ('TRPL301', 'TRPL', 'B', 3, '08:00', '09:40', 'A102'),
  ('MI301',   'MI',   'A', 2, '13:00', '15:30', 'LAB2'),
  ('MI302',   'MI',   'A', 5, '10:00', '12:30', 'LAB2')
) AS j(code, program, section, dow, start_time, end_time, room)
JOIN courses c ON c.code = j.code
JOIN study_programs sp ON sp.code = j.program
JOIN class_groups cg ON cg.study_program_id = sp.id AND cg.cohort_year = 2025 AND cg.section = j.section
JOIN academic_periods ap ON ap.is_active
JOIN classes k ON k.course_id = c.id AND k.class_group_id = cg.id AND k.academic_period_id = ap.id
WHERE NOT EXISTS (
  SELECT 1 FROM class_schedules s WHERE s.class_id = k.id AND s.day_of_week = j.dow AND s.start_time = j.start_time::time
);

-- Pengumuman contoh: jurusan (disematkan), TRPL angkatan 2025, dan kelas TRPL301 TRPL 3A.
INSERT INTO announcements (author_id, scope, department_id, audience, title, body, pinned)
SELECT u.id, 'department', d.id, 'all', 'Selamat datang di Semester Ganjil 2026/2027',
  'Perkuliahan berjalan sesuai kalender akademik. Periksa jadwal hari ini di Beranda dan pengumuman kelas secara berkala.', true
FROM users u CROSS JOIN departments d
WHERE u.identifier = 'ADMKI' AND d.code = 'KI'
  AND NOT EXISTS (SELECT 1 FROM announcements WHERE title = 'Selamat datang di Semester Ganjil 2026/2027');

INSERT INTO announcements (author_id, scope, study_program_id, audience, cohort_year, title, body)
SELECT u.id, 'study_program', sp.id, 'students', 2025, 'Bimbingan akademik angkatan 2025',
  'Mahasiswa TRPL angkatan 2025 wajib bertemu dosen wali sebelum UAS. Jadwal temu disepakati bersama dosen wali masing-masing.'
FROM users u CROSS JOIN study_programs sp
WHERE u.identifier = 'ADMTRPL' AND sp.code = 'TRPL'
  AND NOT EXISTS (SELECT 1 FROM announcements WHERE title = 'Bimbingan akademik angkatan 2025');

INSERT INTO announcements (author_id, scope, class_id, audience, title, body)
SELECT u.id, 'class', k.id, 'all', 'Kuis Stack dan Queue',
  'Kuis singkat pada pertemuan Kamis. Materi: stack, queue, dan penerapannya. Contoh soal: https://meet.google.com/abc-defg-hij'
FROM users u
JOIN courses c ON c.code = 'TRPL301'
JOIN study_programs sp ON sp.code = 'TRPL'
JOIN class_groups cg ON cg.study_program_id = sp.id AND cg.cohort_year = 2025 AND cg.section = 'A'
JOIN academic_periods ap ON ap.is_active
JOIN classes k ON k.course_id = c.id AND k.class_group_id = cg.id AND k.academic_period_id = ap.id
WHERE u.identifier = '198502022010012002'
  AND NOT EXISTS (SELECT 1 FROM announcements WHERE title = 'Kuis Stack dan Queue');

-- Kalender akademik 2026/2027 Ganjil.
INSERT INTO academic_events (academic_period_id, title, kind, starts_on, ends_on, description, created_by)
SELECT ap.id, e.title, e.kind, e.starts_on::date, e.ends_on::date, e.description, u.id
FROM (VALUES
  ('Masa perkuliahan', 'kuliah', '2026-08-24', '2027-01-08', NULL),
  ('Ujian Tengah Semester', 'uts', '2026-10-12', '2026-10-16', NULL),
  ('Libur Natal dan Tahun Baru', 'libur', '2026-12-24', '2027-01-01', NULL),
  ('Ujian Akhir Semester', 'uas', '2027-01-11', '2027-01-22', NULL),
  ('Batas pengesahan nilai akhir', 'lainnya', '2027-01-29', '2027-01-29', 'Nilai akhir kelas harus sudah disahkan Kaprodi.')
) AS e(title, kind, starts_on, ends_on, description)
JOIN academic_periods ap ON ap.start_year = 2026 AND ap.term = 'ganjil'
JOIN users u ON u.identifier = 'ADMKI'
WHERE NOT EXISTS (SELECT 1 FROM academic_events x WHERE x.academic_period_id = ap.id AND x.title = e.title);

-- Fase 4B: profil diperluas. Gelar dipisah dari nama (nama di seed.js memuat gelar); hanya bila gelar belum diisi.
UPDATE lecturers l SET full_name = g.name, academic_title_prefix = g.prefix, academic_title_suffix = g.suffix, gender = g.gender
FROM (VALUES
  ('198001012005011001', 'Andi Pratama', 'Dr.', 'S.T., M.Kom.', 'L'),
  ('198502022010012002', 'Rina Sihombing', NULL, 'S.Kom., M.T.', 'P'),
  ('199003032015041003', 'Budi Nasution', NULL, 'S.T., M.Kom.', 'L'),
  ('199204042018032004', 'Sari Lubis', NULL, 'S.Kom., M.Cs.', 'P')
) AS g(identifier, name, prefix, suffix, gender)
JOIN users u ON u.identifier = g.identifier
WHERE l.user_id = u.id AND l.academic_title_prefix IS NULL AND l.academic_title_suffix IS NULL;

-- Kontak dosen (contoh fiktif).
UPDATE lecturers l SET email = c.email, phone = c.phone, bio = c.bio
FROM (VALUES
  ('198502022010012002', 'rina.sihombing@example.ac.id', '6281260000002', 'Kaprodi TRPL. Minat: rekayasa perangkat lunak dan basis data.'),
  ('199003032015041003', 'budi.nasution@example.ac.id', '6281260000003', 'Pengampu jaringan komputer.')
) AS c(identifier, email, phone, bio)
JOIN users u ON u.identifier = c.identifier
WHERE l.user_id = u.id AND l.email IS NULL;

-- Jenis kelamin semua mahasiswa demo + kontak sebagian (contoh fiktif).
UPDATE students s SET gender = g.gender
FROM (VALUES
  ('2505101001', 'L'), ('2505101002', 'P'), ('2505101003', 'P'), ('2505101004', 'L'), ('2505101005', 'P'),
  ('2502101001', 'L'), ('2502101002', 'P'), ('2502101003', 'L')
) AS g(identifier, gender)
JOIN users u ON u.identifier = g.identifier
WHERE s.user_id = u.id AND s.gender IS NULL;

UPDATE students s SET email = c.email, phone = c.phone, bio = c.bio
FROM (VALUES
  ('2505101001', 'ahmad.fauzi@example.com', '6281370000001', 'Suka Flutter dan desain UI.'),
  ('2505101002', 'bella.siregar@example.com', '6281370000002', NULL),
  ('2502101001', 'hendra.tarigan@example.com', NULL, NULL)
) AS c(identifier, email, phone, bio)
JOIN users u ON u.identifier = c.identifier
WHERE s.user_id = u.id AND s.email IS NULL;

-- Peringatan keamanan: 6× login gagal pada satu NIM (10 menit) dan 5× dari satu IP dengan NIM tak dikenal, kemarin.
-- Penanda `seed` di metadata menjaga seed tetap idempoten.
INSERT INTO audit_logs (action, ip_address, metadata, created_at)
SELECT 'LOGIN_FAILED', '10.10.1.25',
  jsonb_build_object('identifier', '2505101003', 'reason', 'password', 'seed', '4b'),
  now() - interval '1 day' + n * interval '2 minutes'
FROM generate_series(0, 5) AS n
WHERE NOT EXISTS (SELECT 1 FROM audit_logs WHERE metadata->>'seed' = '4b' AND metadata->>'identifier' = '2505101003');

INSERT INTO audit_logs (action, ip_address, metadata, created_at)
SELECT 'LOGIN_FAILED', '203.0.113.7',
  jsonb_build_object('identifier', '99999' || n, 'reason', 'unknown', 'seed', '4b'),
  now() - interval '1 day' + interval '1 hour' + n * interval '1 minute'
FROM generate_series(0, 4) AS n
WHERE NOT EXISTS (SELECT 1 FROM audit_logs WHERE metadata->>'seed' = '4b' AND ip_address = '203.0.113.7');
