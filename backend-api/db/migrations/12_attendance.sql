-- Up Migration
-- Fase 2B: presensi per pertemuan dengan kode 6 digit (tetap selama sesi) dan verifikasi wajah opsional.
CREATE TABLE attendance_sessions (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  class_id UUID NOT NULL REFERENCES classes(id) ON DELETE RESTRICT,
  meeting_number SMALLINT NOT NULL CHECK (meeting_number BETWEEN 1 AND 32),
  -- SHA-256 dari "<session_id>:<kode>"; kode polos hanya selama sesi terbuka (dihapus saat ditutup).
  code_hash CHAR(64) NOT NULL,
  code_plain CHAR(6) CHECK (code_plain ~ '^[0-9]{6}$'),
  require_face BOOLEAN NOT NULL DEFAULT false,
  opened_by UUID NOT NULL REFERENCES lecturers(user_id) ON DELETE RESTRICT,
  opened_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  closes_at TIMESTAMPTZ NOT NULL,
  closed_at TIMESTAMPTZ,
  UNIQUE (class_id, meeting_number)
);
-- Satu sesi belum ditutup per kelas (sesi kedaluwarsa ditutup aplikasi saat terdeteksi).
CREATE UNIQUE INDEX uq_attendance_open_session ON attendance_sessions(class_id) WHERE closed_at IS NULL;

CREATE TABLE attendance_records (
  session_id UUID NOT NULL REFERENCES attendance_sessions(id) ON DELETE CASCADE,
  student_id UUID NOT NULL REFERENCES students(user_id) ON DELETE RESTRICT,
  status VARCHAR(10) NOT NULL CHECK (status IN ('hadir', 'izin', 'sakit', 'alpa')),
  method VARCHAR(10) NOT NULL CHECK (method IN ('code', 'code_face', 'manual')),
  recorded_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_by UUID REFERENCES users(id) ON DELETE SET NULL,
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  PRIMARY KEY (session_id, student_id)
);
CREATE INDEX idx_attendance_records_student ON attendance_records(student_id);

-- Hitungan kode salah per mahasiswa per sesi (batas 5).
CREATE TABLE attendance_attempts (
  session_id UUID NOT NULL REFERENCES attendance_sessions(id) ON DELETE CASCADE,
  student_id UUID NOT NULL REFERENCES students(user_id) ON DELETE CASCADE,
  attempts SMALLINT NOT NULL DEFAULT 0,
  PRIMARY KEY (session_id, student_id)
);

-- Down Migration
DROP TABLE IF EXISTS attendance_attempts;
DROP TABLE IF EXISTS attendance_records;
DROP TABLE IF EXISTS attendance_sessions;
