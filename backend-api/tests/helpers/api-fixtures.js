const crypto = require('crypto');
/**
 * Pembuat data uji untuk test HTTP (supertest) di atas transaksi `openTestTransaction`.
 */
const request = require('supertest');
const { hashPassword } = require('../../src/utils/password');

const API = '/api/v1';
const DEFAULT_PASSWORD = 'Rahasia123';

/** Buat user + profil sesuai role. `db` = objek dari openTestTransaction. Mengembalikan id user. */
async function createUser(db, {
  identifier, role, fullName, password = DEFAULT_PASSWORD, studyProgramCode = null, mustChangePassword = false,
  adminStudyProgramCode = null, cohortYear = null, classGroupId = null, status = 'aktif',
}) {
  const hash = await hashPassword(password);
  const id = (await db.client.query(
    `INSERT INTO users (identifier, role, password_hash, must_change_password)
     VALUES ($1, $2, $3, $4) RETURNING id`,
    [identifier, role, hash, mustChangePassword],
  )).rows[0].id;
  if (role === 'student') {
    await db.client.query(
      `INSERT INTO students (user_id, full_name, study_program_id, cohort_year, class_group_id, status)
       VALUES ($1, $2, (SELECT id FROM study_programs WHERE code = $3), $4, $5, $6)`,
      [id, fullName, studyProgramCode, cohortYear, classGroupId, status],
    );
  } else if (role === 'lecturer') {
    await db.client.query(
      "INSERT INTO lecturers (user_id, full_name, department_id) VALUES ($1, $2, (SELECT id FROM departments WHERE code = 'KI'))",
      [id, fullName],
    );
  } else if (adminStudyProgramCode) {
    await db.client.query(
      `INSERT INTO admins (user_id, full_name, scope, study_program_id)
       VALUES ($1, $2, 'study_program', (SELECT id FROM study_programs WHERE code = $3))`,
      [id, fullName, adminStudyProgramCode],
    );
  } else {
    await db.client.query(
      "INSERT INTO admins (user_id, full_name, department_id) VALUES ($1, $2, (SELECT id FROM departments WHERE code = 'KI'))",
      [id, fullName],
    );
  }
  return id;
}

/** Login lewat API dan kembalikan token (gagal → lempar error dengan status). */
async function tokenFor(app, identifier, password = DEFAULT_PASSWORD) {
  const response = await request(app).post(`${API}/auth/login`).send({ identifier, password });
  if (response.status !== 200) throw new Error(`Login ${identifier} gagal: ${response.status}`);
  return response.body.data.token;
}

/** Buat periode akademik; bila `active`, periode lain dinonaktifkan dulu. Mengembalikan id. */
async function createPeriod(db, { startYear, term, active = false }) {
  if (active) await db.client.query('UPDATE academic_periods SET is_active = false WHERE is_active');
  const startsOn = term === 'ganjil' ? `${startYear}-08-01` : `${startYear + 1}-02-01`;
  const endsOn = term === 'ganjil' ? `${startYear + 1}-01-31` : `${startYear + 1}-07-31`;
  return (await db.client.query(
    `INSERT INTO academic_periods (start_year, term, starts_on, ends_on, is_active)
     VALUES ($1, $2, $3, $4, $5)
     ON CONFLICT (start_year, term) DO UPDATE SET is_active = EXCLUDED.is_active RETURNING id`,
    [startYear, term, startsOn, endsOn, active],
  )).rows[0].id;
}

/** Buat rombel di prodi `studyProgramCode`. Mengembalikan id. */
async function createClassGroup(db, { studyProgramCode, cohortYear, section, advisorId = null }) {
  return (await db.client.query(
    `INSERT INTO class_groups (study_program_id, cohort_year, section, advisor_lecturer_id)
     VALUES ((SELECT id FROM study_programs WHERE code = $1), $2, $3, $4) RETURNING id`,
    [studyProgramCode, cohortYear, section, advisorId],
  )).rows[0].id;
}

/** Buat kelas (MK × rombel × periode) dengan dosen, koordinator, dan anggota `source = rombel`. Mengembalikan id. */
async function createClass(db, { courseId, classGroupId, periodId, lecturerIds = [], coordinatorId = null, studentIds = [] }) {
  const classId = (await db.client.query(
    'INSERT INTO classes (course_id, class_group_id, academic_period_id) VALUES ($1, $2, $3) RETURNING id',
    [courseId, classGroupId, periodId],
  )).rows[0].id;
  for (const lecturerId of lecturerIds) {
    await db.client.query(
      'INSERT INTO class_lecturers (class_id, lecturer_id, is_coordinator) VALUES ($1, $2, $3)',
      [classId, lecturerId, lecturerId === coordinatorId],
    );
  }
  for (const studentId of studentIds) {
    await db.client.query("INSERT INTO class_members (class_id, student_id, source) VALUES ($1, $2, 'rombel')", [classId, studentId]);
  }
  return classId;
}

const auth = (token) => ({ Authorization: `Bearer ${token}` });

/** Pengumpulan langsung di DB: teks saja, file saja (`withFile`), atau keduanya. */
async function createSubmission(db, { assignmentId, studentId, answerText = null, withFile = false, isLatest = true }) {
  const file = withFile
    ? ['jawaban.pdf', `${crypto.randomUUID()}.pdf`, 'application/pdf', 1024, 'a'.repeat(64)]
    : [null, null, null, null, null];
  const result = await db.client.query(
    `INSERT INTO assignment_submissions
       (assignment_id, student_id, answer_text, original_filename, stored_filename, mime_type, size_bytes, sha256, is_latest)
     VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9) RETURNING id`,
    [assignmentId, studentId, answerText, ...file, isLatest],
  );
  return { id: result.rows[0].id };
}

/** Sesi presensi langsung di DB. `closed` = sudah ditutup (kode polos dihapus). */
async function createAttendanceSession(db, { classId, lecturerId, meetingNumber, code = '123456', requireFace = false, closed = false }) {
  const id = crypto.randomUUID();
  const hash = crypto.createHash('sha256').update(`${id}:${code}`).digest('hex');
  await db.client.query(
    `INSERT INTO attendance_sessions (id, class_id, meeting_number, code_hash, code_plain, require_face, opened_by, opened_at, closes_at, closed_at)
     VALUES ($1, $2, $3, $4, $5, $6, $7, now() - interval '30 minutes',
             CASE WHEN $8 THEN now() - interval '15 minutes' ELSE now() + interval '15 minutes' END,
             CASE WHEN $8 THEN now() - interval '15 minutes' END)`,
    [id, classId, meetingNumber, hash, closed ? null : code, requireFace, lecturerId, closed],
  );
  return { id, code };
}

const { letterFor, pointsFor } = require('../../src/modules/grades/scale');

/** Batch nilai (Fase 3). `studyProgramCode` = prodi pemilik batch. */
async function createGradeBatch(db, { kind = 'class', classId = null, studyProgramCode, periodId = null, status = 'draft', createdBy }) {
  const reviewed = status === 'approved' || status === 'returned';
  const result = await db.client.query(
    `INSERT INTO grade_batches (kind, class_id, study_program_id, academic_period_id, status, created_by,
       submitted_by, submitted_at, reviewed_at)
     VALUES ($1, $2, (SELECT id FROM study_programs WHERE code = $3), $4, $5, $6,
       CASE WHEN $7 THEN $6::uuid END, CASE WHEN $7 THEN now() END, CASE WHEN $8 THEN now() END)
     RETURNING id`,
    [kind, classId, studyProgramCode, periodId, status, createdBy, status !== 'draft', reviewed],
  );
  return result.rows[0].id;
}

/** Nilai MK; huruf & bobot dihitung dari angka, atau dari `letter` bila angka kosong (impor). */
async function createCourseGrade(db, { batchId, studentId, courseId, periodId, score = null, letter = null, source = 'class' }) {
  const graded = score === null ? { letter, points: pointsFor(letter) } : letterFor(score);
  const result = await db.client.query(
    `INSERT INTO course_grades (batch_id, student_id, course_id, academic_period_id, score, letter, points, source)
     VALUES ($1, $2, $3, $4, $5, $6, $7, $8) RETURNING id`,
    [batchId, studentId, courseId, periodId, score, graded.letter, graded.points, source],
  );
  return result.rows[0].id;
}

/** Slot jadwal langsung di DB (periode disalin dari kelas). Mengembalikan id. */
async function createClassSchedule(db, { classId, dayOfWeek, startTime, endTime, room }) {
  const result = await db.client.query(
    `INSERT INTO class_schedules (class_id, academic_period_id, day_of_week, start_time, end_time, room)
     SELECT id, academic_period_id, $2, $3, $4, $5 FROM classes WHERE id = $1 RETURNING id`,
    [classId, dayOfWeek, startTime, endTime, room],
  );
  return result.rows[0].id;
}

/** Pengumuman langsung di DB. `scope` department memakai jurusan KI. Mengembalikan id. */
async function createAnnouncement(db, {
  authorId, scope, studyProgramCode = null, classId = null, audience = 'all', cohortYear = null, classGroupId = null,
  title = 'Pengumuman', body = 'Isi pengumuman.', pinned = false, expiresAt = null, createdAt = null,
}) {
  const result = await db.client.query(
    `INSERT INTO announcements (author_id, scope, department_id, study_program_id, class_id, audience, cohort_year, class_group_id,
       title, body, pinned, expires_at, created_at)
     VALUES ($1, $2::varchar, CASE WHEN $2::varchar = 'department' THEN (SELECT id FROM departments WHERE code = 'KI') END,
       (SELECT id FROM study_programs WHERE code = $3), $4, $5, $6, $7, $8, $9, $10, $11, COALESCE($12::timestamptz, now()))
     RETURNING id`,
    [authorId, scope, studyProgramCode, classId, audience, cohortYear, classGroupId, title, body, pinned, expiresAt, createdAt],
  );
  return result.rows[0].id;
}

/** Agenda kalender langsung di DB. Mengembalikan id. */
async function createAcademicEvent(db, { periodId, title, kind = 'lainnya', startsOn, endsOn, createdBy }) {
  const result = await db.client.query(
    `INSERT INTO academic_events (academic_period_id, title, kind, starts_on, ends_on, created_by)
     VALUES ($1, $2, $3, $4, $5, $6) RETURNING id`,
    [periodId, title, kind, startsOn, endsOn, createdBy],
  );
  return result.rows[0].id;
}

module.exports = {
  createGradeBatch, createCourseGrade, createClassSchedule, createAnnouncement, createAcademicEvent,
  API, DEFAULT_PASSWORD, createUser, createPeriod, createClassGroup, createClass, createSubmission, createAttendanceSession, tokenFor, auth,
};
