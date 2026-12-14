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
