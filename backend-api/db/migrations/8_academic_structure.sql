-- Up Migration
-- Fase 1A: jurusan, periode akademik, rombel, cakupan admin, dan jabatan dosen.

CREATE TABLE departments (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  code VARCHAR(10) NOT NULL UNIQUE,
  name VARCHAR(150) NOT NULL UNIQUE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
INSERT INTO departments (code, name) VALUES ('KI', 'Teknik Komputer dan Informatika');

-- Prodi: milik jurusan, punya jenjang dan masa studi normal.
UPDATE study_programs SET code = 'TMG', name = 'Teknologi Multimedia Grafis', updated_at = now()
WHERE code = 'TRMG';
INSERT INTO study_programs (code, name) VALUES
  ('MI', 'Manajemen Informatika'),
  ('TK', 'Teknik Komputer'),
  ('TRPL', 'Teknologi Rekayasa Perangkat Lunak'),
  ('TMG', 'Teknologi Multimedia Grafis')
ON CONFLICT DO NOTHING;

ALTER TABLE study_programs
  ADD COLUMN department_id UUID REFERENCES departments(id) ON DELETE RESTRICT,
  ADD COLUMN degree_level VARCHAR(2),
  ADD COLUMN max_semester SMALLINT;
UPDATE study_programs SET
  department_id = (SELECT id FROM departments WHERE code = 'KI'),
  degree_level = CASE WHEN code IN ('MI', 'TK') THEN 'D3' ELSE 'D4' END,
  max_semester = CASE WHEN code IN ('MI', 'TK') THEN 6 ELSE 8 END;
ALTER TABLE study_programs
  ALTER COLUMN department_id SET NOT NULL,
  ALTER COLUMN degree_level SET NOT NULL,
  ALTER COLUMN max_semester SET NOT NULL,
  ADD CONSTRAINT study_programs_degree_level_check CHECK (degree_level IN ('D3', 'D4')),
  ADD CONSTRAINT study_programs_max_semester_check CHECK (max_semester IN (6, 8));

CREATE TABLE academic_periods (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  start_year SMALLINT NOT NULL CHECK (start_year BETWEEN 2000 AND 2100),
  term VARCHAR(6) NOT NULL CHECK (term IN ('ganjil', 'genap')),
  starts_on DATE NOT NULL,
  ends_on DATE NOT NULL,
  is_active BOOLEAN NOT NULL DEFAULT false,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  CHECK (ends_on > starts_on),
  UNIQUE (start_year, term)
);
CREATE UNIQUE INDEX uq_one_active_period ON academic_periods ((true)) WHERE is_active;

CREATE TABLE class_groups (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  study_program_id UUID NOT NULL REFERENCES study_programs(id) ON DELETE RESTRICT,
  cohort_year SMALLINT NOT NULL CHECK (cohort_year BETWEEN 2000 AND 2100),
  section VARCHAR(3) NOT NULL CHECK (section ~ '^[A-Z]{1,3}$'),
  advisor_lecturer_id UUID REFERENCES lecturers(user_id) ON DELETE SET NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE (study_program_id, cohort_year, section)
);

ALTER TABLE students
  ADD COLUMN cohort_year SMALLINT CHECK (cohort_year BETWEEN 2000 AND 2100),
  ADD COLUMN class_group_id UUID REFERENCES class_groups(id) ON DELETE RESTRICT,
  ADD COLUMN status VARCHAR(10) NOT NULL DEFAULT 'aktif' CHECK (status IN ('aktif', 'cuti', 'lulus', 'keluar')),
  ADD COLUMN semester_adjustment SMALLINT NOT NULL DEFAULT 0 CHECK (semester_adjustment BETWEEN -8 AND 8);
CREATE INDEX idx_students_class_group ON students(class_group_id);

-- Admin bercakupan: seluruh jurusan atau satu prodi. Admin yang sudah ada menjadi admin jurusan.
ALTER TABLE admins
  ADD COLUMN scope VARCHAR(15) NOT NULL DEFAULT 'department' CHECK (scope IN ('department', 'study_program')),
  ADD COLUMN department_id UUID REFERENCES departments(id) ON DELETE RESTRICT,
  ADD COLUMN study_program_id UUID REFERENCES study_programs(id) ON DELETE RESTRICT;
UPDATE admins SET department_id = (SELECT id FROM departments WHERE code = 'KI');
ALTER TABLE admins ADD CONSTRAINT admins_scope_target_check CHECK (
  (scope = 'department' AND department_id IS NOT NULL AND study_program_id IS NULL)
  OR (scope = 'study_program' AND study_program_id IS NOT NULL)
);

ALTER TABLE lecturers ADD COLUMN department_id UUID REFERENCES departments(id) ON DELETE RESTRICT;
UPDATE lecturers SET department_id = (SELECT id FROM departments WHERE code = 'KI');

CREATE TABLE lecturer_positions (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  lecturer_id UUID NOT NULL REFERENCES lecturers(user_id) ON DELETE CASCADE,
  position VARCHAR(8) NOT NULL CHECK (position IN ('kajur', 'sekjur', 'kaprodi', 'kalab')),
  department_id UUID REFERENCES departments(id) ON DELETE RESTRICT,
  study_program_id UUID REFERENCES study_programs(id) ON DELETE RESTRICT,
  starts_on DATE NOT NULL DEFAULT current_date,
  ends_on DATE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  CHECK (
    (position IN ('kajur', 'sekjur') AND department_id IS NOT NULL AND study_program_id IS NULL)
    OR (position IN ('kaprodi', 'kalab') AND study_program_id IS NOT NULL AND department_id IS NULL)
  )
);
CREATE UNIQUE INDEX uq_active_position
  ON lecturer_positions (position, COALESCE(department_id, study_program_id)) WHERE ends_on IS NULL;
CREATE INDEX idx_lecturer_positions_lecturer ON lecturer_positions(lecturer_id);

-- Down Migration
DROP TABLE IF EXISTS lecturer_positions;
ALTER TABLE lecturers DROP COLUMN IF EXISTS department_id;
ALTER TABLE admins DROP CONSTRAINT IF EXISTS admins_scope_target_check;
ALTER TABLE admins DROP COLUMN IF EXISTS study_program_id, DROP COLUMN IF EXISTS department_id, DROP COLUMN IF EXISTS scope;
ALTER TABLE students
  DROP COLUMN IF EXISTS semester_adjustment,
  DROP COLUMN IF EXISTS status,
  DROP COLUMN IF EXISTS class_group_id,
  DROP COLUMN IF EXISTS cohort_year;
DROP TABLE IF EXISTS class_groups;
DROP TABLE IF EXISTS academic_periods;
ALTER TABLE study_programs
  DROP COLUMN IF EXISTS max_semester,
  DROP COLUMN IF EXISTS degree_level,
  DROP COLUMN IF EXISTS department_id;
UPDATE study_programs SET code = 'TRMG', name = 'Teknologi Rekayasa Multimedia Grafis', updated_at = now()
WHERE code = 'TMG';
DROP TABLE IF EXISTS departments;
