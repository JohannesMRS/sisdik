-- Up Migration
-- Fase 2A: link pertemuan per kelas, jawaban teks pada pengumpulan (file opsional), dan nilai tugas.
ALTER TABLE classes
  ADD COLUMN meeting_url VARCHAR(500),
  ADD CONSTRAINT classes_meeting_url_https CHECK (meeting_url IS NULL OR meeting_url ~ '^https://');

ALTER TABLE assignment_submissions
  ADD COLUMN answer_text TEXT,
  ALTER COLUMN original_filename DROP NOT NULL,
  ALTER COLUMN stored_filename DROP NOT NULL,
  ALTER COLUMN mime_type DROP NOT NULL,
  ALTER COLUMN size_bytes DROP NOT NULL,
  ALTER COLUMN sha256 DROP NOT NULL,
  ADD CONSTRAINT submission_answer_length CHECK (answer_text IS NULL OR char_length(answer_text) <= 20000),
  -- File lengkap (kelima kolom) atau tidak ada sama sekali.
  ADD CONSTRAINT submission_file_complete CHECK (
    (original_filename IS NULL AND stored_filename IS NULL AND mime_type IS NULL AND size_bytes IS NULL AND sha256 IS NULL)
    OR (original_filename IS NOT NULL AND stored_filename IS NOT NULL AND mime_type IS NOT NULL
      AND size_bytes IS NOT NULL AND sha256 IS NOT NULL)
  ),
  ADD CONSTRAINT submission_has_content CHECK (
    original_filename IS NOT NULL OR (answer_text IS NOT NULL AND btrim(answer_text) <> '')
  );

-- Nilai per tugas × mahasiswa; submission_id = kiriman yang dinilai (NULL bila tidak mengumpulkan).
CREATE TABLE assignment_grades (
  assignment_id UUID NOT NULL REFERENCES assignments(id) ON DELETE CASCADE,
  student_id UUID NOT NULL REFERENCES students(user_id) ON DELETE RESTRICT,
  submission_id UUID REFERENCES assignment_submissions(id) ON DELETE SET NULL,
  score NUMERIC(4,1) NOT NULL CHECK (score >= 0 AND score <= 100),
  comment VARCHAR(2000),
  graded_by UUID NOT NULL REFERENCES lecturers(user_id) ON DELETE RESTRICT,
  graded_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  PRIMARY KEY (assignment_id, student_id)
);

-- Down Migration
DROP TABLE IF EXISTS assignment_grades;
-- Kiriman teks saja tidak bisa disimpan di skema lama.
DELETE FROM assignment_submissions WHERE original_filename IS NULL;
ALTER TABLE assignment_submissions
  DROP CONSTRAINT IF EXISTS submission_has_content,
  DROP CONSTRAINT IF EXISTS submission_file_complete,
  DROP CONSTRAINT IF EXISTS submission_answer_length,
  DROP COLUMN IF EXISTS answer_text,
  ALTER COLUMN original_filename SET NOT NULL,
  ALTER COLUMN stored_filename SET NOT NULL,
  ALTER COLUMN mime_type SET NOT NULL,
  ALTER COLUMN size_bytes SET NOT NULL,
  ALTER COLUMN sha256 SET NOT NULL;
ALTER TABLE classes
  DROP CONSTRAINT IF EXISTS classes_meeting_url_https,
  DROP COLUMN IF EXISTS meeting_url;
