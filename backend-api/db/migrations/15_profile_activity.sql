-- Up Migration
-- Fase 4B: profil diperluas (jenis kelamin, bio, kontak, gelar dosen) dan indeks untuk log aktivitas & peringatan.
ALTER TABLE students
  ADD COLUMN gender CHAR(1) CHECK (gender IN ('L', 'P')),
  ADD COLUMN bio VARCHAR(300),
  ADD COLUMN email VARCHAR(120),
  ADD COLUMN phone VARCHAR(20);

ALTER TABLE lecturers
  ADD COLUMN gender CHAR(1) CHECK (gender IN ('L', 'P')),
  ADD COLUMN bio VARCHAR(300),
  ADD COLUMN email VARCHAR(120),
  ADD COLUMN phone VARCHAR(20),
  ADD COLUMN academic_title_prefix VARCHAR(30),
  ADD COLUMN academic_title_suffix VARCHAR(60);

ALTER TABLE admins
  ADD COLUMN gender CHAR(1) CHECK (gender IN ('L', 'P')),
  ADD COLUMN bio VARCHAR(300),
  ADD COLUMN email VARCHAR(120),
  ADD COLUMN phone VARCHAR(20);

CREATE INDEX idx_audit_action_time ON audit_logs (action, created_at DESC);
CREATE INDEX idx_audit_ip_time ON audit_logs (ip_address, created_at DESC) WHERE action = 'LOGIN_FAILED';

-- Down Migration
DROP INDEX IF EXISTS idx_audit_ip_time;
DROP INDEX IF EXISTS idx_audit_action_time;
ALTER TABLE admins DROP COLUMN phone, DROP COLUMN email, DROP COLUMN bio, DROP COLUMN gender;
ALTER TABLE lecturers DROP COLUMN academic_title_suffix, DROP COLUMN academic_title_prefix,
  DROP COLUMN phone, DROP COLUMN email, DROP COLUMN bio, DROP COLUMN gender;
ALTER TABLE students DROP COLUMN phone, DROP COLUMN email, DROP COLUMN bio, DROP COLUMN gender;
