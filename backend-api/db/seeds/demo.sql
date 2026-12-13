-- Struktur akademik demo Fase 1A. Dijalankan oleh `npm run seed` (scripts/seed.js) setelah akun dibuat.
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

-- Hubungan lama mahasiswa/dosen ↔ MK masih dipakai aplikasi sampai Fase 1B (kelas per rombel).
INSERT INTO lecturer_courses (lecturer_id, course_id)
SELECT u.id, c.id FROM users u JOIN courses c ON c.code IN ('TRPL301', 'TRPL302', 'UMM301')
WHERE u.identifier = '198502022010012002'
ON CONFLICT DO NOTHING;
INSERT INTO lecturer_courses (lecturer_id, course_id)
SELECT u.id, c.id FROM users u JOIN courses c ON c.code IN ('MI301', 'MI302')
WHERE u.identifier = '199003032015041003'
ON CONFLICT DO NOTHING;

INSERT INTO student_courses (student_id, course_id, academic_term)
SELECT s.user_id, c.id, '2026/2027 Ganjil'
FROM students s JOIN study_programs sp ON sp.id = s.study_program_id
JOIN courses c ON c.semester = 3 AND (c.study_program_id = s.study_program_id OR c.study_program_id IS NULL)
WHERE s.cohort_year = 2025
ON CONFLICT DO NOTHING;

-- Tugas contoh dengan deadline relatif hari seed dijalankan.
INSERT INTO assignments (course_id, created_by, title, description, deadline)
SELECT c.id, u.id, a.title, a.description, now() + a.days * interval '1 day'
FROM (VALUES
  ('TRPL302', 'Tugas 1: Layout Mobile', 'Buat tampilan aplikasi sesuai rancangan UI.', 7),
  ('TRPL301', 'Tugas 1: Struktur Data', 'Implementasikan stack dan queue.', 10)
) AS a(code, title, description, days)
JOIN courses c ON c.code = a.code
JOIN users u ON u.identifier = '198502022010012002'
WHERE NOT EXISTS (SELECT 1 FROM assignments x WHERE x.course_id = c.id AND x.title = a.title);
