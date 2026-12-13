-- Up Migration
-- Fase 1B selesai: pengambilan MK per individu digantikan kelas. Tugas wajib berada di kelas.
-- Gagal (sengaja) bila masih ada tugas tanpa class_id: data demo lama tidak dikonversi ("mulai bersih").
DROP TABLE student_courses;
DROP TABLE lecturer_courses;
DROP INDEX IF EXISTS idx_assignments_course;
ALTER TABLE assignments DROP COLUMN course_id;
ALTER TABLE assignments ALTER COLUMN class_id SET NOT NULL;

-- Down Migration
ALTER TABLE assignments ALTER COLUMN class_id DROP NOT NULL;
ALTER TABLE assignments ADD COLUMN course_id UUID REFERENCES courses(id);
UPDATE assignments a SET course_id = c.course_id FROM classes c WHERE c.id = a.class_id;
CREATE INDEX idx_assignments_course ON assignments(course_id);
CREATE TABLE lecturer_courses (
  lecturer_id UUID NOT NULL REFERENCES lecturers(user_id) ON DELETE CASCADE,
  course_id UUID NOT NULL REFERENCES courses(id) ON DELETE CASCADE,
  PRIMARY KEY (lecturer_id, course_id)
);
CREATE TABLE student_courses (
  student_id UUID NOT NULL REFERENCES students(user_id) ON DELETE CASCADE,
  course_id UUID NOT NULL REFERENCES courses(id) ON DELETE CASCADE,
  academic_term VARCHAR(20) NOT NULL,
  PRIMARY KEY (student_id, course_id)
);
