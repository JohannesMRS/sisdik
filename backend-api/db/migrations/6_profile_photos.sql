-- Up Migration
-- Foto profil: hanya nama file acak di folder uploads/profile-photos, bukan isi foto.
ALTER TABLE users
  ADD COLUMN photo_filename VARCHAR(100),
  ADD COLUMN photo_updated_at TIMESTAMPTZ;

-- Program studi dibatasi empat prodi yang sah (atau kosong).
ALTER TABLE students
  ADD CONSTRAINT students_study_program_check CHECK (
    study_program IS NULL OR study_program IN (
      'Manajemen Informatika',
      'Teknik Komputer',
      'Teknologi Rekayasa Perangkat Lunak',
      'Teknologi Rekayasa Multimedia Grafis'
    )
  );

-- Down Migration
ALTER TABLE students DROP CONSTRAINT IF EXISTS students_study_program_check;
ALTER TABLE users
  DROP COLUMN IF EXISTS photo_updated_at,
  DROP COLUMN IF EXISTS photo_filename;
