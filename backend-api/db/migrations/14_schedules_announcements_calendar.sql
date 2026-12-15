-- Up Migration
-- Fase 4A: jadwal per kelas (menggantikan course_schedules per MK), pengumuman bersasaran, kalender akademik.
CREATE EXTENSION IF NOT EXISTS btree_gist;

CREATE TABLE class_schedules (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  class_id UUID NOT NULL REFERENCES classes(id) ON DELETE CASCADE,
  -- Salinan periode kelas agar constraint ruang bisa dicek tanpa join.
  academic_period_id UUID NOT NULL REFERENCES academic_periods(id) ON DELETE RESTRICT,
  day_of_week SMALLINT NOT NULL CHECK (day_of_week BETWEEN 1 AND 6),
  start_time TIME NOT NULL CHECK (start_time >= '06:00'),
  end_time TIME NOT NULL CHECK (end_time <= '22:00'),
  room VARCHAR(30) NOT NULL CHECK (room <> '' AND room = upper(btrim(room))),
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  CHECK (end_time > start_time),
  -- Rentang [mulai, selesai) dalam menit: selesai = mulai kelas lain tidak dianggap bentrok.
  CONSTRAINT class_schedules_room_conflict EXCLUDE USING gist (
    academic_period_id WITH =,
    room WITH =,
    day_of_week WITH =,
    int4range((EXTRACT(EPOCH FROM start_time) / 60)::int, (EXTRACT(EPOCH FROM end_time) / 60)::int) WITH &&
  )
);
CREATE INDEX idx_class_schedules_class ON class_schedules(class_id);
CREATE INDEX idx_class_schedules_period_day ON class_schedules(academic_period_id, day_of_week);

DROP TABLE course_schedules;

CREATE TABLE announcements (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  author_id UUID NOT NULL REFERENCES users(id) ON DELETE RESTRICT,
  scope VARCHAR(13) NOT NULL CHECK (scope IN ('department', 'study_program', 'class')),
  department_id UUID REFERENCES departments(id) ON DELETE CASCADE,
  study_program_id UUID REFERENCES study_programs(id) ON DELETE CASCADE,
  class_id UUID REFERENCES classes(id) ON DELETE CASCADE,
  audience VARCHAR(9) NOT NULL DEFAULT 'all' CHECK (audience IN ('all', 'students', 'lecturers')),
  cohort_year SMALLINT,
  class_group_id UUID REFERENCES class_groups(id) ON DELETE CASCADE,
  title VARCHAR(150) NOT NULL CHECK (btrim(title) <> ''),
  body TEXT NOT NULL CHECK (btrim(body) <> '' AND char_length(body) <= 5000),
  pinned BOOLEAN NOT NULL DEFAULT false,
  expires_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  CONSTRAINT announcements_target_check CHECK (
    (scope = 'department' AND department_id IS NOT NULL AND study_program_id IS NULL AND class_id IS NULL
      AND cohort_year IS NULL AND class_group_id IS NULL)
    OR (scope = 'study_program' AND study_program_id IS NOT NULL AND department_id IS NULL AND class_id IS NULL
      AND NOT (cohort_year IS NOT NULL AND class_group_id IS NOT NULL))
    OR (scope = 'class' AND class_id IS NOT NULL AND department_id IS NULL AND study_program_id IS NULL
      AND cohort_year IS NULL AND class_group_id IS NULL AND audience = 'all')
  )
);
CREATE INDEX idx_announcements_created ON announcements(created_at DESC);
CREATE INDEX idx_announcements_class ON announcements(class_id) WHERE class_id IS NOT NULL;
CREATE INDEX idx_announcements_program ON announcements(study_program_id) WHERE study_program_id IS NOT NULL;

CREATE TABLE academic_events (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  academic_period_id UUID NOT NULL REFERENCES academic_periods(id) ON DELETE CASCADE,
  title VARCHAR(150) NOT NULL CHECK (btrim(title) <> ''),
  kind VARCHAR(8) NOT NULL CHECK (kind IN ('kuliah', 'uts', 'uas', 'libur', 'lainnya')),
  starts_on DATE NOT NULL,
  ends_on DATE NOT NULL,
  description VARCHAR(1000),
  created_by UUID NOT NULL REFERENCES users(id) ON DELETE RESTRICT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  CHECK (ends_on >= starts_on)
);
CREATE INDEX idx_academic_events_period ON academic_events(academic_period_id, starts_on);

-- Down Migration
DROP TABLE IF EXISTS academic_events;
DROP TABLE IF EXISTS announcements;
CREATE TABLE course_schedules (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  course_id UUID NOT NULL REFERENCES courses(id) ON DELETE CASCADE,
  day_of_week SMALLINT NOT NULL CHECK (day_of_week BETWEEN 1 AND 7),
  start_time TIME NOT NULL,
  end_time TIME NOT NULL,
  room VARCHAR(50),
  CHECK (end_time > start_time)
);
DROP TABLE IF EXISTS class_schedules;
DROP EXTENSION IF EXISTS btree_gist;
