-- Up Migration
-- Fase 3: nilai akhir resmi. Status mengikuti batch (kelas atau file impor); IPS/IPK dihitung saat dibaca.
CREATE TABLE grade_batches (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  kind VARCHAR(6) NOT NULL CHECK (kind IN ('class', 'import')),
  class_id UUID REFERENCES classes(id) ON DELETE RESTRICT,
  study_program_id UUID NOT NULL REFERENCES study_programs(id) ON DELETE RESTRICT,
  academic_period_id UUID REFERENCES academic_periods(id) ON DELETE RESTRICT,
  status VARCHAR(9) NOT NULL DEFAULT 'draft' CHECK (status IN ('draft', 'submitted', 'approved', 'returned')),
  submitted_by UUID REFERENCES users(id) ON DELETE SET NULL,
  submitted_at TIMESTAMPTZ,
  reviewed_by UUID REFERENCES users(id) ON DELETE SET NULL,
  reviewed_at TIMESTAMPTZ,
  review_note VARCHAR(1000),
  created_by UUID NOT NULL REFERENCES users(id) ON DELETE RESTRICT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  CHECK ((kind = 'class') = (class_id IS NOT NULL))
);
CREATE UNIQUE INDEX uq_grade_batch_class ON grade_batches(class_id) WHERE class_id IS NOT NULL;
CREATE INDEX idx_grade_batches_program_status ON grade_batches(study_program_id, status);

CREATE TABLE course_grades (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  batch_id UUID NOT NULL REFERENCES grade_batches(id) ON DELETE CASCADE,
  student_id UUID NOT NULL REFERENCES students(user_id) ON DELETE RESTRICT,
  course_id UUID NOT NULL REFERENCES courses(id) ON DELETE RESTRICT,
  academic_period_id UUID NOT NULL REFERENCES academic_periods(id) ON DELETE RESTRICT,
  score NUMERIC(4,1) CHECK (score BETWEEN 0 AND 100),
  letter CHAR(1) NOT NULL,
  points SMALLINT NOT NULL,
  source VARCHAR(6) NOT NULL CHECK (source IN ('class', 'import')),
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_by UUID REFERENCES users(id) ON DELETE SET NULL,
  UNIQUE (student_id, course_id, academic_period_id),
  -- Huruf & bobot harus sesuai skala; bila ada angka, huruf harus sesuai angkanya.
  CONSTRAINT course_grade_letter_points CHECK (
    (letter, points) IN (('A', 4), ('B', 3), ('C', 2), ('D', 1), ('E', 0))
  ),
  CONSTRAINT course_grade_score_letter CHECK (
    score IS NULL OR letter = CASE
      WHEN score >= 81 THEN 'A' WHEN score >= 71 THEN 'B' WHEN score >= 61 THEN 'C' WHEN score >= 41 THEN 'D' ELSE 'E' END
  )
);
CREATE INDEX idx_course_grades_batch ON course_grades(batch_id);

CREATE TABLE grade_revisions (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  course_grade_id UUID NOT NULL REFERENCES course_grades(id) ON DELETE CASCADE,
  old_score NUMERIC(4,1),
  old_letter CHAR(1) NOT NULL,
  new_score NUMERIC(4,1) NOT NULL CHECK (new_score BETWEEN 0 AND 100),
  new_letter CHAR(1) NOT NULL CHECK (new_letter IN ('A', 'B', 'C', 'D', 'E')),
  reason VARCHAR(1000) NOT NULL,
  requested_by UUID NOT NULL REFERENCES users(id) ON DELETE RESTRICT,
  requested_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  status VARCHAR(8) NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'approved', 'rejected')),
  decided_by UUID REFERENCES users(id) ON DELETE SET NULL,
  decided_at TIMESTAMPTZ,
  decision_note VARCHAR(1000)
);
CREATE UNIQUE INDEX uq_grade_revision_pending ON grade_revisions(course_grade_id) WHERE status = 'pending';

-- IPK kini dihitung dari nilai disahkan.
ALTER TABLE students DROP COLUMN gpa;

-- Down Migration
ALTER TABLE students ADD COLUMN gpa NUMERIC(3,2) NOT NULL DEFAULT 0 CHECK (gpa >= 0 AND gpa <= 4);
DROP TABLE IF EXISTS grade_revisions;
DROP TABLE IF EXISTS course_grades;
DROP TABLE IF EXISTS grade_batches;
