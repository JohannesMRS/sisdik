-- Up Migration
-- Fase 1B: kelas = MK kurikulum × rombel × periode, dengan dosen pengampu (satu koordinator) dan anggota.
CREATE TABLE classes (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  course_id UUID NOT NULL REFERENCES courses(id) ON DELETE RESTRICT,
  class_group_id UUID NOT NULL REFERENCES class_groups(id) ON DELETE RESTRICT,
  academic_period_id UUID NOT NULL REFERENCES academic_periods(id) ON DELETE RESTRICT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE (course_id, class_group_id, academic_period_id)
);
CREATE INDEX idx_classes_group_period ON classes(class_group_id, academic_period_id);

CREATE TABLE class_lecturers (
  class_id UUID NOT NULL REFERENCES classes(id) ON DELETE CASCADE,
  lecturer_id UUID NOT NULL REFERENCES lecturers(user_id) ON DELETE RESTRICT,
  is_coordinator BOOLEAN NOT NULL DEFAULT false,
  PRIMARY KEY (class_id, lecturer_id)
);
CREATE UNIQUE INDEX uq_class_coordinator ON class_lecturers(class_id) WHERE is_coordinator;
CREATE INDEX idx_class_lecturers_lecturer ON class_lecturers(lecturer_id);

CREATE TABLE class_members (
  class_id UUID NOT NULL REFERENCES classes(id) ON DELETE CASCADE,
  student_id UUID NOT NULL REFERENCES students(user_id) ON DELETE RESTRICT,
  source VARCHAR(10) NOT NULL DEFAULT 'rombel' CHECK (source IN ('rombel', 'manual')),
  added_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  removed_at TIMESTAMPTZ,
  PRIMARY KEY (class_id, student_id)
);
CREATE INDEX idx_class_members_student ON class_members(student_id);

-- Tugas pindah ke kelas. NULL sementara; menjadi NOT NULL di migrasi 10 setelah kode lama dilepas.
ALTER TABLE assignments
  ADD COLUMN class_id UUID REFERENCES classes(id) ON DELETE RESTRICT,
  ADD COLUMN attachment_original_filename VARCHAR(255),
  ADD COLUMN attachment_stored_filename VARCHAR(100),
  ADD COLUMN attachment_mime_type VARCHAR(150),
  ADD COLUMN attachment_size_bytes INTEGER,
  ADD COLUMN attachment_sha256 CHAR(64),
  ADD CONSTRAINT assignments_attachment_complete CHECK (
    (attachment_original_filename IS NULL AND attachment_stored_filename IS NULL AND attachment_mime_type IS NULL
      AND attachment_size_bytes IS NULL AND attachment_sha256 IS NULL)
    OR (attachment_original_filename IS NOT NULL AND attachment_stored_filename IS NOT NULL AND attachment_mime_type IS NOT NULL
      AND attachment_size_bytes IS NOT NULL AND attachment_sha256 IS NOT NULL)
  );
CREATE INDEX idx_assignments_class ON assignments(class_id);

-- Down Migration
DROP INDEX IF EXISTS idx_assignments_class;
ALTER TABLE assignments
  DROP CONSTRAINT IF EXISTS assignments_attachment_complete,
  DROP COLUMN IF EXISTS attachment_sha256,
  DROP COLUMN IF EXISTS attachment_size_bytes,
  DROP COLUMN IF EXISTS attachment_mime_type,
  DROP COLUMN IF EXISTS attachment_stored_filename,
  DROP COLUMN IF EXISTS attachment_original_filename,
  DROP COLUMN IF EXISTS class_id;
DROP TABLE IF EXISTS class_members;
DROP TABLE IF EXISTS class_lecturers;
DROP TABLE IF EXISTS classes;
