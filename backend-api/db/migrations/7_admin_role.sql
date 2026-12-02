-- Up Migration
-- Role admin/staf akademik. Nilai enum baru tidak dipakai di migrasi ini
-- (PostgreSQL melarang memakai nilai enum baru di transaksi yang sama).
ALTER TYPE user_role ADD VALUE IF NOT EXISTS 'admin';

CREATE TABLE admins (
  user_id UUID PRIMARY KEY REFERENCES users(id) ON DELETE CASCADE,
  full_name VARCHAR(150) NOT NULL
);

-- Program studi kini dikelola admin (menggantikan CHECK migrasi 6).
CREATE TABLE study_programs (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  code VARCHAR(10) NOT NULL UNIQUE,
  name VARCHAR(100) NOT NULL UNIQUE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

INSERT INTO study_programs (code, name) VALUES
  ('MI', 'Manajemen Informatika'),
  ('TK', 'Teknik Komputer'),
  ('TRPL', 'Teknologi Rekayasa Perangkat Lunak'),
  ('TRMG', 'Teknologi Rekayasa Multimedia Grafis');

-- Pindahkan prodi mahasiswa dari kolom teks ke FK.
ALTER TABLE students
  ADD COLUMN study_program_id UUID REFERENCES study_programs(id) ON DELETE RESTRICT;

UPDATE students s SET study_program_id = sp.id
FROM study_programs sp
WHERE sp.name = s.study_program;

ALTER TABLE students DROP CONSTRAINT IF EXISTS students_study_program_check;
ALTER TABLE students DROP COLUMN study_program;

-- Prodi mata kuliah; NULL = MK Umum (muncul untuk semua prodi).
ALTER TABLE courses
  ADD COLUMN study_program_id UUID REFERENCES study_programs(id) ON DELETE RESTRICT;

-- Down Migration
-- Catatan: nilai enum 'admin' tidak bisa dihapus dari user_role oleh PostgreSQL; nilai itu tetap ada.
ALTER TABLE students ADD COLUMN study_program VARCHAR(100);

-- Hanya 4 prodi asli yang dikembalikan; prodi buatan admin dikosongkan agar CHECK migrasi 6 bisa dipasang.
UPDATE students s SET study_program = sp.name
FROM study_programs sp
WHERE sp.id = s.study_program_id
  AND sp.name IN (
    'Manajemen Informatika',
    'Teknik Komputer',
    'Teknologi Rekayasa Perangkat Lunak',
    'Teknologi Rekayasa Multimedia Grafis'
  );

ALTER TABLE students
  ADD CONSTRAINT students_study_program_check CHECK (
    study_program IS NULL OR study_program IN (
      'Manajemen Informatika',
      'Teknik Komputer',
      'Teknologi Rekayasa Perangkat Lunak',
      'Teknologi Rekayasa Multimedia Grafis'
    )
  );

ALTER TABLE courses DROP COLUMN IF EXISTS study_program_id;
ALTER TABLE students DROP COLUMN IF EXISTS study_program_id;
DROP TABLE IF EXISTS study_programs;
DROP TABLE IF EXISTS admins;
