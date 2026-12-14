/**
 * Modul dosen berbasis kelas (Fase 1B). Kepemilikan lewat `class_lecturers`: semua dosen pengampu kelas
 * boleh mengelola tugas dan melihat pengumpulan. Di luar kelasnya → 404 + ACCESS_DENIED.
 */
const fs = require('fs/promises');
const { summaries } = require('../grades/academic-record');
const path = require('path');
const crypto = require('crypto');
const { query, pool } = require('../../config/db');
const { publicError } = require('../../middlewares/authenticate');
const { writeAudit } = require('../../utils/audit');
const { validateUpload, ATTACHMENT_KINDS } = require('../../utils/fileValidation');
const { computeSemester, classGroupName, getActivePeriod, periodLabel } = require('../../utils/semester');

const UPLOAD_DIR = path.resolve(__dirname, '../../../uploads');
const ATTACHMENT_DIR = path.join(UPLOAD_DIR, 'assignment-attachments');

async function deniedAudit(lecturerId, ipAddress, entityType, entityId) {
  await writeAudit({ userId: lecturerId, action: 'ACCESS_DENIED', entityType, entityId, ipAddress });
}

async function denied(lecturerId, ipAddress, entityType, entityId, message) {
  await deniedAudit(lecturerId, ipAddress, entityType, entityId);
  return publicError(404, 'NOT_FOUND', message);
}

const toAttachment = (row) => (row.attachment_original_filename
  ? { filename: row.attachment_original_filename, sizeBytes: row.attachment_size_bytes }
  : null);

const CLASS_SELECT = `
  SELECT c.id, c.course_id, c.meeting_url, co.code, co.name, co.credits, co.semester,
         cg.cohort_year, cg.section, sp.code AS program_code,
         ap.start_year, ap.term, ap.is_active AS period_active, cl.is_coordinator,
         (SELECT COUNT(*) FROM class_members m WHERE m.class_id = c.id AND m.removed_at IS NULL) AS member_count
  FROM class_lecturers cl
  JOIN classes c ON c.id = cl.class_id
  JOIN courses co ON co.id = c.course_id
  JOIN class_groups cg ON cg.id = c.class_group_id
  JOIN study_programs sp ON sp.id = cg.study_program_id
  JOIN academic_periods ap ON ap.id = c.academic_period_id`;

async function teamOf(classIds) {
  const result = await query(
    `SELECT cl.class_id, l.full_name, cl.is_coordinator FROM class_lecturers cl JOIN lecturers l ON l.user_id = cl.lecturer_id
     WHERE cl.class_id = ANY($1::uuid[]) ORDER BY cl.is_coordinator DESC, l.full_name`,
    [classIds],
  );
  const byClass = new Map();
  for (const row of result.rows) {
    if (!byClass.has(row.class_id)) byClass.set(row.class_id, []);
    byClass.get(row.class_id).push({ name: row.full_name, isCoordinator: row.is_coordinator });
  }
  return byClass;
}

async function schedulesOf(courseIds) {
  const result = await query(
    `SELECT course_id, day_of_week, start_time, end_time, room FROM course_schedules
     WHERE course_id = ANY($1::uuid[]) ORDER BY day_of_week, start_time`,
    [courseIds],
  );
  const byCourse = new Map();
  for (const row of result.rows) {
    if (!byCourse.has(row.course_id)) byCourse.set(row.course_id, []);
    byCourse.get(row.course_id).push({ dayOfWeek: row.day_of_week, startTime: row.start_time, endTime: row.end_time, room: row.room });
  }
  return byCourse;
}

function toClass(row, team, schedules) {
  const period = { startYear: row.start_year, term: row.term };
  const semester = computeSemester(period, { cohortYear: row.cohort_year });
  return {
    id: row.id,
    course: { code: row.code, name: row.name, credits: row.credits, semester: row.semester },
    classGroupName: classGroupName(row.program_code, semester, row.section, row.cohort_year),
    period: { label: periodLabel(period), isActive: row.period_active },
    isCoordinator: row.is_coordinator,
    lecturers: team.get(row.id) ?? [],
    memberCount: Number(row.member_count),
    meetingUrl: row.meeting_url,
    schedules: schedules.get(row.course_id) ?? [],
  };
}

async function getClasses(lecturerId) {
  const result = await query(`${CLASS_SELECT} WHERE cl.lecturer_id = $1 AND ap.is_active ORDER BY co.semester, co.code, cg.section`, [lecturerId]);
  const [team, schedules] = await Promise.all([
    teamOf(result.rows.map((row) => row.id)),
    schedulesOf(result.rows.map((row) => row.course_id)),
  ]);
  return result.rows.map((row) => toClass(row, team, schedules));
}

/** Link pertemuan daring kelas; `null` menghapus. Hanya dosen pengampu. */
async function setMeetingUrl(lecturerId, classId, meetingUrl, ipAddress) {
  const result = await query(
    `UPDATE classes c SET meeting_url = $3
     WHERE c.id = $2 AND EXISTS (SELECT 1 FROM class_lecturers cl WHERE cl.class_id = c.id AND cl.lecturer_id = $1)
     RETURNING c.meeting_url`,
    [lecturerId, classId, meetingUrl],
  );
  if (!result.rows[0]) throw await denied(lecturerId, ipAddress, 'class', classId, 'Kelas tidak ditemukan.');
  await writeAudit({
    userId: lecturerId, action: 'CLASS_MEETING_URL_UPDATED', entityType: 'class', entityId: classId, ipAddress,
    metadata: { cleared: meetingUrl === null },
  });
  return { meetingUrl: result.rows[0].meeting_url };
}

const ASSIGNMENT_SELECT = `
  SELECT a.id, a.class_id, a.title, a.description, a.deadline,
         a.attachment_original_filename, a.attachment_size_bytes, cr.full_name AS creator_name,
         (SELECT COUNT(*) FROM assignment_submissions s WHERE s.assignment_id = a.id AND s.is_latest) AS submission_count
  FROM assignments a
  JOIN lecturers cr ON cr.user_id = a.created_by`;

const toAssignment = (row) => ({
  id: row.id,
  title: row.title,
  description: row.description,
  deadline: row.deadline,
  submissionCount: Number(row.submission_count),
  attachment: toAttachment(row),
  createdBy: { name: row.creator_name },
});

async function getClass(lecturerId, classId, ipAddress) {
  const result = await query(`${CLASS_SELECT} WHERE cl.lecturer_id = $1 AND c.id = $2`, [lecturerId, classId]);
  if (!result.rows[0]) throw await denied(lecturerId, ipAddress, 'class', classId, 'Kelas tidak ditemukan.');
  const row = result.rows[0];
  const [team, schedules, assignments] = await Promise.all([
    teamOf([classId]),
    schedulesOf([row.course_id]),
    query(`${ASSIGNMENT_SELECT} WHERE a.class_id = $1 ORDER BY a.deadline ASC`, [classId]),
  ]);
  return { ...toClass(row, team, schedules), assignments: assignments.rows.map(toAssignment) };
}

async function getHomeAssignments(lecturerId) {
  const result = await query(
    `SELECT a.id, a.title, a.description, a.deadline, co.code AS course_code, co.name AS course_name,
            cg.cohort_year, cg.section, sp.code AS program_code, ap.start_year, ap.term,
            (SELECT COUNT(*) FROM assignment_submissions s WHERE s.assignment_id = a.id AND s.is_latest) AS submission_count
     FROM class_lecturers cl
     JOIN classes c ON c.id = cl.class_id
     JOIN academic_periods ap ON ap.id = c.academic_period_id AND ap.is_active
     JOIN courses co ON co.id = c.course_id
     JOIN class_groups cg ON cg.id = c.class_group_id
     JOIN study_programs sp ON sp.id = cg.study_program_id
     JOIN assignments a ON a.class_id = c.id
     WHERE cl.lecturer_id = $1
     ORDER BY a.deadline ASC`,
    [lecturerId],
  );
  return result.rows.map((row) => ({
    id: row.id,
    courseCode: row.course_code,
    courseName: row.course_name,
    classGroupName: classGroupName(row.program_code, computeSemester({ startYear: row.start_year, term: row.term }, { cohortYear: row.cohort_year }), row.section, row.cohort_year),
    title: row.title,
    description: row.description,
    deadline: row.deadline,
    submissionCount: Number(row.submission_count),
  }));
}

async function createAssignment(lecturerId, classId, body, ipAddress) {
  const owned = await query(
    'SELECT 1 FROM class_lecturers WHERE lecturer_id = $1 AND class_id = $2',
    [lecturerId, classId],
  );
  if (!owned.rows[0]) throw await denied(lecturerId, ipAddress, 'class', classId, 'Kelas tidak ditemukan.');
  if (new Date(body.deadline) <= new Date()) throw publicError(400, 'INVALID_DEADLINE', 'Deadline harus di masa depan.');

  const result = await query(
    `INSERT INTO assignments (class_id, created_by, title, description, deadline)
     VALUES ($1, $2, $3, $4, $5) RETURNING id, title, description, deadline`,
    [classId, lecturerId, body.title, body.description, body.deadline],
  );
  await writeAudit({ userId: lecturerId, action: 'ASSIGNMENT_CREATED', entityType: 'assignment', entityId: result.rows[0].id, ipAddress });
  return { ...result.rows[0], attachment: null };
}

/** Tugas di kelas tempat dosen mengajar; null bila tidak ada. */
async function ownedAssignment(lecturerId, assignmentId) {
  const result = await query(
    `SELECT a.id, a.class_id, a.title, a.description, a.deadline,
            a.attachment_original_filename, a.attachment_stored_filename, a.attachment_mime_type,
            a.attachment_size_bytes, a.attachment_sha256,
            co.code AS course_code, co.name AS course_name
     FROM assignments a
     JOIN class_lecturers cl ON cl.class_id = a.class_id AND cl.lecturer_id = $1
     JOIN classes c ON c.id = a.class_id
     JOIN courses co ON co.id = c.course_id
     WHERE a.id = $2`,
    [lecturerId, assignmentId],
  );
  return result.rows[0] ?? null;
}

async function requireAssignment(lecturerId, assignmentId, ipAddress) {
  const row = await ownedAssignment(lecturerId, assignmentId);
  if (!row) throw await denied(lecturerId, ipAddress, 'assignment', assignmentId, 'Tugas tidak ditemukan.');
  return row;
}

async function updateAssignment(lecturerId, assignmentId, body, ipAddress) {
  const owned = await requireAssignment(lecturerId, assignmentId, ipAddress);
  if (new Date(body.deadline) <= new Date()) throw publicError(400, 'INVALID_DEADLINE', 'Deadline harus di masa depan.');
  const result = await query(
    `UPDATE assignments SET title = $1, description = $2, deadline = $3, updated_at = now()
     WHERE id = $4 RETURNING id, title, description, deadline`,
    [body.title, body.description, body.deadline, assignmentId],
  );
  await writeAudit({ userId: lecturerId, action: 'ASSIGNMENT_UPDATED', entityType: 'assignment', entityId: assignmentId, ipAddress });
  return { ...result.rows[0], attachment: toAttachment(owned) };
}

const removeStored = (name) => (name ? fs.rm(path.join(ATTACHMENT_DIR, name), { force: true }) : Promise.resolve());

async function deleteAssignment(lecturerId, assignmentId, ipAddress) {
  const owned = await requireAssignment(lecturerId, assignmentId, ipAddress);
  const submissions = await query('SELECT 1 FROM assignment_submissions WHERE assignment_id = $1 LIMIT 1', [assignmentId]);
  if (submissions.rows[0]) throw publicError(409, 'ASSIGNMENT_HAS_SUBMISSIONS', 'Tugas sudah memiliki pengumpulan dan tidak dapat dihapus.');
  await query('DELETE FROM assignments WHERE id = $1', [assignmentId]);
  await writeAudit({ userId: lecturerId, action: 'ASSIGNMENT_DELETED', entityType: 'assignment', entityId: assignmentId, ipAddress });
  await removeStored(owned.attachment_stored_filename);
  return null;
}

/**
 * Simpan lampiran: tulis file baru → UPDATE + audit dalam transaksi → hapus file lama setelah commit.
 * Bila transaksi gagal, file baru dihapus sehingga tidak ada baris yang menunjuk file hilang.
 */
async function uploadAttachment(lecturerId, assignmentId, file, ipAddress) {
  const owned = await requireAssignment(lecturerId, assignmentId, ipAddress);
  validateUpload(file, ATTACHMENT_KINDS);
  const storedFilename = `${crypto.randomUUID()}${path.extname(file.originalname).toLowerCase()}`;
  const sha256 = crypto.createHash('sha256').update(file.buffer).digest('hex');
  await fs.mkdir(ATTACHMENT_DIR, { recursive: true });
  await fs.writeFile(path.join(ATTACHMENT_DIR, storedFilename), file.buffer);

  const client = await pool.connect();
  try {
    await client.query('BEGIN');
    await client.query(
      `UPDATE assignments SET attachment_original_filename = $2, attachment_stored_filename = $3, attachment_mime_type = $4,
              attachment_size_bytes = $5, attachment_sha256 = $6, updated_at = now() WHERE id = $1`,
      [assignmentId, file.originalname, storedFilename, file.mimetype, file.size, sha256],
    );
    await client.query(
      `INSERT INTO audit_logs (user_id, action, entity_type, entity_id, ip_address, metadata)
       VALUES ($1, 'ASSIGNMENT_ATTACHMENT_UPLOADED', 'assignment', $2, $3, '{}'::jsonb)`,
      [lecturerId, assignmentId, ipAddress],
    );
    await client.query('COMMIT');
  } catch (error) {
    await client.query('ROLLBACK');
    await removeStored(storedFilename);
    throw error;
  } finally {
    client.release();
  }
  await removeStored(owned.attachment_stored_filename);
  return { filename: file.originalname, sizeBytes: file.size };
}

async function removeAttachment(lecturerId, assignmentId, ipAddress) {
  const owned = await requireAssignment(lecturerId, assignmentId, ipAddress);
  if (!owned.attachment_stored_filename) throw publicError(404, 'NOT_FOUND', 'Tugas tidak memiliki lampiran.');
  await query(
    `UPDATE assignments SET attachment_original_filename = NULL, attachment_stored_filename = NULL, attachment_mime_type = NULL,
            attachment_size_bytes = NULL, attachment_sha256 = NULL, updated_at = now() WHERE id = $1`,
    [assignmentId],
  );
  await writeAudit({ userId: lecturerId, action: 'ASSIGNMENT_ATTACHMENT_REMOVED', entityType: 'assignment', entityId: assignmentId, ipAddress });
  await removeStored(owned.attachment_stored_filename);
}

/** Baca file lampiran dan cek SHA-256 (dipakai juga oleh modul mahasiswa). */
async function readAttachment(row) {
  if (!row.attachment_stored_filename) throw publicError(404, 'NOT_FOUND', 'Tugas tidak memiliki lampiran.');
  let buffer;
  try { buffer = await fs.readFile(path.join(ATTACHMENT_DIR, row.attachment_stored_filename)); }
  catch (_) { throw publicError(404, 'FILE_NOT_FOUND', 'File lampiran tidak ditemukan.'); }
  if (crypto.createHash('sha256').update(buffer).digest('hex') !== row.attachment_sha256) {
    throw publicError(500, 'FILE_INTEGRITY_ERROR', 'File gagal diverifikasi integritasnya.');
  }
  return { buffer, originalFilename: row.attachment_original_filename, mimeType: row.attachment_mime_type };
}

async function downloadAttachment(lecturerId, assignmentId, ipAddress) {
  const owned = await requireAssignment(lecturerId, assignmentId, ipAddress);
  const file = await readAttachment(owned);
  await writeAudit({ userId: lecturerId, action: 'ASSIGNMENT_ATTACHMENT_DOWNLOADED', entityType: 'assignment', entityId: assignmentId, ipAddress });
  return file;
}

/**
 * Mahasiswa yang relevan untuk satu tugas: anggota aktif kelas + anggota yang sudah dikeluarkan tetapi punya kiriman.
 * Kiriman = versi terbaru (`is_latest`); nilai dari `assignment_grades`.
 */
const STUDENT_ROWS = `
  SELECT st.user_id AS student_id, st.full_name, u.identifier AS nim, (m.removed_at IS NOT NULL) AS removed,
         s.id AS submission_id, s.answer_text, s.original_filename, s.size_bytes, s.submitted_at,
         g.score, g.comment, g.graded_at, gl.full_name AS grader_name
  FROM assignments a
  JOIN class_members m ON m.class_id = a.class_id
  JOIN students st ON st.user_id = m.student_id
  JOIN users u ON u.id = st.user_id
  LEFT JOIN assignment_submissions s ON s.assignment_id = a.id AND s.student_id = st.user_id AND s.is_latest
  LEFT JOIN assignment_grades g ON g.assignment_id = a.id AND g.student_id = st.user_id
  LEFT JOIN lecturers gl ON gl.user_id = g.graded_by
  WHERE a.id = $1 AND (m.removed_at IS NULL OR s.id IS NOT NULL)`;

const toGrade = (row) => (row.score === null ? null : {
  score: Number(row.score), comment: row.comment, gradedAt: row.graded_at, gradedBy: { name: row.grader_name },
});
const toFile = (row) => (row.original_filename ? { filename: row.original_filename, sizeBytes: row.size_bytes } : null);

async function getSubmissions(lecturerId, assignmentId, ipAddress) {
  const owned = await requireAssignment(lecturerId, assignmentId, ipAddress);
  const result = await query(`${STUDENT_ROWS} ORDER BY st.full_name`, [assignmentId]);
  const rows = result.rows;
  return {
    assignment: {
      id: owned.id,
      classId: owned.class_id,
      title: owned.title,
      description: owned.description,
      courseCode: owned.course_code,
      courseName: owned.course_name,
      deadline: owned.deadline,
      attachment: toAttachment(owned),
    },
    summary: {
      memberCount: rows.filter((row) => !row.removed).length,
      submittedCount: rows.filter((row) => row.submission_id).length,
      gradedCount: rows.filter((row) => row.score !== null).length,
    },
    // Jawaban teks lengkap hanya di detail per mahasiswa agar daftar tetap ringan.
    students: rows.map((row) => ({
      studentId: row.student_id,
      name: row.full_name,
      nim: row.nim,
      removed: row.removed,
      submission: row.submission_id ? {
        id: row.submission_id, submittedAt: row.submitted_at, hasAnswer: Boolean(row.answer_text), file: toFile(row),
      } : null,
      grade: toGrade(row),
    })),
  };
}

async function studentRow(lecturerId, assignmentId, studentId, ipAddress) {
  const owned = await requireAssignment(lecturerId, assignmentId, ipAddress);
  const result = await query(`${STUDENT_ROWS} AND st.user_id = $2`, [assignmentId, studentId]);
  if (!result.rows[0]) throw publicError(404, 'NOT_FOUND', 'Mahasiswa tidak ditemukan di kelas ini.');
  return { owned, row: result.rows[0] };
}

async function getStudentSubmission(lecturerId, assignmentId, studentId, ipAddress) {
  const { row } = await studentRow(lecturerId, assignmentId, studentId, ipAddress);
  return {
    student: { id: row.student_id, name: row.full_name, nim: row.nim, removed: row.removed },
    submission: row.submission_id ? {
      id: row.submission_id, submittedAt: row.submitted_at, answerText: row.answer_text, file: toFile(row),
    } : null,
    grade: toGrade(row),
  };
}

/** Simpan/ubah nilai (upsert). Tanpa kiriman hanya setelah deadline. Audit GRADE_SAVED {studentId, from, to}. */
async function saveGrade(lecturerId, assignmentId, studentId, { score, comment }, ipAddress) {
  const { owned, row } = await studentRow(lecturerId, assignmentId, studentId, ipAddress);
  if (!row.submission_id && new Date(owned.deadline) > new Date()) {
    throw publicError(400, 'NOT_SUBMITTED_YET', 'Mahasiswa belum mengumpulkan dan deadline belum lewat.');
  }
  const saved = await query(
    `INSERT INTO assignment_grades (assignment_id, student_id, submission_id, score, comment, graded_by, graded_at)
     VALUES ($1, $2, $3, $4, $5, $6, now())
     ON CONFLICT (assignment_id, student_id) DO UPDATE
       SET submission_id = EXCLUDED.submission_id, score = EXCLUDED.score, comment = EXCLUDED.comment,
           graded_by = EXCLUDED.graded_by, graded_at = now()
     RETURNING score, comment, graded_at`,
    [assignmentId, studentId, row.submission_id, score, comment ?? null, lecturerId],
  );
  await writeAudit({
    userId: lecturerId, action: 'GRADE_SAVED', entityType: 'assignment', entityId: assignmentId, ipAddress,
    metadata: { studentId, from: row.score === null ? null : Number(row.score), to: score },
  });
  const result = saved.rows[0];
  return { score: Number(result.score), comment: result.comment, gradedAt: result.graded_at };
}

async function downloadSubmission(lecturerId, submissionId, ipAddress) {
  const result = await query(
    `SELECT s.original_filename, s.mime_type, s.stored_filename, s.sha256
     FROM assignment_submissions s
     JOIN assignments a ON a.id = s.assignment_id
     JOIN class_lecturers cl ON cl.class_id = a.class_id AND cl.lecturer_id = $1
     WHERE s.id = $2`,
    [lecturerId, submissionId],
  );
  if (!result.rows[0]) throw await denied(lecturerId, ipAddress, 'submission', submissionId, 'File pengumpulan tidak ditemukan.');
  const row = result.rows[0];
  // Kiriman teks saja tidak punya file.
  if (!row.stored_filename) throw publicError(404, 'NOT_FOUND', 'Pengumpulan ini tidak memiliki file.');
  let buffer;
  try { buffer = await fs.readFile(path.join(UPLOAD_DIR, row.stored_filename)); }
  catch (_) { throw publicError(404, 'FILE_NOT_FOUND', 'File pengumpulan tidak ditemukan.'); }
  if (crypto.createHash('sha256').update(buffer).digest('hex') !== row.sha256) {
    throw publicError(500, 'FILE_INTEGRITY_ERROR', 'File gagal diverifikasi integritasnya.');
  }
  await writeAudit({ userId: lecturerId, action: 'SUBMISSION_DOWNLOADED', entityType: 'submission', entityId: submissionId, ipAddress });
  return { buffer, originalFilename: row.original_filename, mimeType: row.mime_type };
}

/** Rombel yang diwalikan dosen beserta mahasiswanya. */
async function getAdvisees(lecturerId) {
  const period = await getActivePeriod(query);
  const groups = await query(
    `SELECT cg.id, cg.cohort_year, cg.section, sp.code AS program_code
     FROM class_groups cg JOIN study_programs sp ON sp.id = cg.study_program_id
     WHERE cg.advisor_lecturer_id = $1 ORDER BY sp.code, cg.cohort_year DESC, cg.section`,
    [lecturerId],
  );
  const students = await query(
    `SELECT s.class_group_id, u.id, u.identifier, s.full_name, s.status, s.cohort_year, s.semester_adjustment
     FROM students s JOIN users u ON u.id = s.user_id
     WHERE s.class_group_id = ANY($1::uuid[]) ORDER BY s.full_name`,
    [groups.rows.map((row) => row.id)],
  );
  const academic = await summaries(students.rows.map((row) => row.id));
  return groups.rows.map((group) => ({
    classGroup: {
      id: group.id,
      name: classGroupName(group.program_code, computeSemester(period, { cohortYear: group.cohort_year }), group.section, group.cohort_year),
    },
    students: students.rows.filter((row) => row.class_group_id === group.id).map((row) => ({
      id: row.id,
      name: row.full_name,
      nim: row.identifier,
      status: row.status,
      semester: computeSemester(period, { cohortYear: row.cohort_year, semesterAdjustment: row.semester_adjustment }),
      ...academic.get(row.id),
    })),
  }));
}

module.exports = {
  getStudentSubmission,
  saveGrade,
  setMeetingUrl,
  getHomeAssignments,
  getClasses,
  getClass,
  createAssignment,
  updateAssignment,
  deleteAssignment,
  uploadAttachment,
  removeAttachment,
  downloadAttachment,
  readAttachment,
  getSubmissions,
  downloadSubmission,
  getAdvisees,
};
