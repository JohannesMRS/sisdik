const crypto = require('crypto');
const fs = require('fs/promises');
const path = require('path');
const { pool, query } = require('../../config/db');
const { publicError } = require('../../middlewares/authenticate');
const { validateUpload, SUBMISSION_KINDS } = require('../../utils/fileValidation');
const { writeAudit } = require('../../utils/audit');
const { readAttachment } = require('../lecturers/service');
const { computeSemester, classGroupName, periodLabel } = require('../../utils/semester');

async function deniedAudit(userId, ipAddress, entityType, entityId) {
  await writeAudit({ userId, action: 'ACCESS_DENIED', entityType, entityId, ipAddress });
}

function assignmentStatus(row) {
  if (row.submitted_at) return 'Sudah dikumpulkan';
  if (new Date(row.deadline) < new Date()) return 'Lewat deadline';
  return 'Belum dikumpulkan';
}

/** Kelas tempat mahasiswa menjadi anggota aktif (belum dikeluarkan). */
const MEMBER_JOIN = `JOIN class_members m ON m.class_id = a.class_id AND m.student_id = $1 AND m.removed_at IS NULL`;

const toAttachment = (row) => (row.attachment_original_filename
  ? { filename: row.attachment_original_filename, sizeBytes: row.attachment_size_bytes }
  : null);

async function denied(studentId, ipAddress, entityType, entityId, message) {
  await deniedAudit(studentId, ipAddress, entityType, entityId);
  return publicError(404, 'NOT_FOUND', message);
}

async function getHomeAssignments(studentId) {
  const result = await query(`
    SELECT a.id, co.code AS course_code, co.name AS course_name, a.title, a.description,
           a.deadline, s.submitted_at
    FROM assignments a
    ${MEMBER_JOIN}
    JOIN classes c ON c.id = a.class_id
    JOIN academic_periods ap ON ap.id = c.academic_period_id AND ap.is_active
    JOIN courses co ON co.id = c.course_id
    LEFT JOIN LATERAL (
      SELECT submitted_at FROM assignment_submissions
      WHERE assignment_id = a.id AND student_id = $1 AND is_latest = true
    ) s ON true
    WHERE s.submitted_at IS NOT NULL OR a.deadline >= now() - interval '30 days'
    ORDER BY (s.submitted_at IS NULL) DESC,
             CASE WHEN s.submitted_at IS NULL THEN a.deadline END ASC,
             a.deadline DESC
    LIMIT 20
  `, [studentId]);

  return result.rows.map((row) => ({
    id: row.id,
    courseCode: row.course_code,
    courseName: row.course_name,
    title: row.title,
    description: row.description,
    deadline: row.deadline,
    status: assignmentStatus(row),
  }));
}

const CLASS_SELECT = `
  SELECT c.id, c.course_id, c.meeting_url, co.code, co.name, co.credits, co.semester,
         cg.cohort_year, cg.section, sp.code AS program_code,
         ap.id AS period_id, ap.start_year, ap.term, ap.is_active AS period_active
  FROM class_members m
  JOIN classes c ON c.id = m.class_id
  JOIN courses co ON co.id = c.course_id
  JOIN class_groups cg ON cg.id = c.class_group_id
  JOIN study_programs sp ON sp.id = cg.study_program_id
  JOIN academic_periods ap ON ap.id = c.academic_period_id
  WHERE m.student_id = $1 AND m.removed_at IS NULL`;

async function classExtras(rows) {
  const classIds = rows.map((row) => row.id);
  const [lecturers, schedules] = await Promise.all([
    query(`SELECT cl.class_id, l.full_name, cl.is_coordinator FROM class_lecturers cl JOIN lecturers l ON l.user_id = cl.lecturer_id
           WHERE cl.class_id = ANY($1::uuid[]) ORDER BY cl.is_coordinator DESC, l.full_name`, [classIds]),
    query(`SELECT course_id, day_of_week, start_time, end_time, room FROM course_schedules
           WHERE course_id = ANY($1::uuid[]) ORDER BY day_of_week, start_time`, [rows.map((row) => row.course_id)]),
  ]);
  return (row) => ({
    id: row.id,
    course: { code: row.code, name: row.name, credits: row.credits, semester: row.semester },
    classGroupName: classGroupName(row.program_code, computeSemester({ startYear: row.start_year, term: row.term }, { cohortYear: row.cohort_year }), row.section, row.cohort_year),
    period: { id: row.period_id, label: periodLabel({ startYear: row.start_year, term: row.term }), isActive: row.period_active },
    meetingUrl: row.meeting_url,
    lecturers: lecturers.rows.filter((item) => item.class_id === row.id).map((item) => ({ name: item.full_name, isCoordinator: item.is_coordinator })),
    schedules: schedules.rows.filter((item) => item.course_id === row.course_id)
      .map((item) => ({ dayOfWeek: item.day_of_week, startTime: item.start_time, endTime: item.end_time, room: item.room })),
  });
}

/** Semua kelas (periode aktif dulu, lalu riwayat terbaru). */
async function getClasses(studentId) {
  const result = await query(`${CLASS_SELECT} ORDER BY ap.is_active DESC, ap.start_year DESC, ap.term DESC, co.code`, [studentId]);
  const toClass = await classExtras(result.rows);
  return result.rows.map(toClass);
}

async function getClassDetail(studentId, classId, ipAddress) {
  const result = await query(`${CLASS_SELECT} AND c.id = $2`, [studentId, classId]);
  if (!result.rows[0]) throw await denied(studentId, ipAddress, 'class', classId, 'Kelas tidak ditemukan.');
  const toClass = await classExtras(result.rows);
  const assignments = await query(`
    SELECT a.id, a.title, a.deadline, a.attachment_original_filename, a.attachment_size_bytes, s.submitted_at
    FROM assignments a
    LEFT JOIN LATERAL (
      SELECT submitted_at FROM assignment_submissions
      WHERE assignment_id = a.id AND student_id = $2 AND is_latest = true
    ) s ON true
    WHERE a.class_id = $1 ORDER BY a.deadline ASC
  `, [classId, studentId]);
  // Nilai akhir hanya tampil setelah disahkan Kaprodi (Fase 3).
  const finalGrade = (await query(
    `SELECT g.score, g.letter FROM course_grades g
     JOIN grade_batches b ON b.id = g.batch_id AND b.class_id = $1 AND b.status = 'approved'
     WHERE g.student_id = $2`,
    [classId, studentId],
  )).rows[0];
  return {
    ...toClass(result.rows[0]),
    finalGrade: finalGrade ? { score: finalGrade.score === null ? null : Number(finalGrade.score), letter: finalGrade.letter.trim() } : null,
    assignments: assignments.rows.map((row) => ({
      id: row.id, title: row.title, deadline: row.deadline, status: assignmentStatus(row), attachment: toAttachment(row),
    })),
  };
}

const ASSIGNMENT_SELECT = `
  SELECT a.id, a.class_id, a.title, a.description, a.deadline,
         a.attachment_original_filename, a.attachment_stored_filename, a.attachment_mime_type,
         a.attachment_size_bytes, a.attachment_sha256,
         co.code AS course_code, co.name AS course_name
  FROM assignments a
  ${MEMBER_JOIN}
  JOIN classes c ON c.id = a.class_id
  JOIN courses co ON co.id = c.course_id`;

async function memberAssignment(studentId, assignmentId, ipAddress) {
  const result = await query(`${ASSIGNMENT_SELECT} WHERE a.id = $2`, [studentId, assignmentId]);
  if (!result.rows[0]) throw await denied(studentId, ipAddress, 'assignment', assignmentId, 'Tugas tidak ditemukan.');
  return result.rows[0];
}

async function getAssignmentDetail(studentId, assignmentId, ipAddress) {
  const row = await memberAssignment(studentId, assignmentId, ipAddress);
  const [latest, grade] = await Promise.all([
    query(
      `SELECT answer_text, original_filename, size_bytes, submitted_at FROM assignment_submissions
       WHERE assignment_id = $1 AND student_id = $2 AND is_latest`,
      [assignmentId, studentId],
    ),
    query('SELECT score, comment, graded_at FROM assignment_grades WHERE assignment_id = $1 AND student_id = $2', [assignmentId, studentId]),
  ]);
  const sub = latest.rows[0];
  const graded = grade.rows[0];
  return {
    id: row.id,
    classId: row.class_id,
    courseCode: row.course_code,
    courseName: row.course_name,
    title: row.title,
    description: row.description,
    deadline: row.deadline,
    attachment: toAttachment(row),
    status: assignmentStatus({ deadline: row.deadline, submitted_at: sub?.submitted_at }),
    submission: sub ? {
      answerText: sub.answer_text,
      file: sub.original_filename ? { filename: sub.original_filename, sizeBytes: sub.size_bytes } : null,
      submittedAt: sub.submitted_at,
    } : null,
    grade: graded ? { score: Number(graded.score), comment: graded.comment, gradedAt: graded.graded_at } : null,
  };
}

async function downloadAttachment(studentId, assignmentId, ipAddress) {
  const row = await memberAssignment(studentId, assignmentId, ipAddress);
  const file = await readAttachment(row);
  await writeAudit({ userId: studentId, action: 'ASSIGNMENT_ATTACHMENT_DOWNLOADED', entityType: 'assignment', entityId: assignmentId, ipAddress });
  return file;
}

async function getSubmissionHistory(studentId, assignmentId, ipAddress) {
  await memberAssignment(studentId, assignmentId, ipAddress);
  const result = await query(`
    SELECT id, original_filename, mime_type, size_bytes, submitted_at, is_latest
    FROM assignment_submissions
    WHERE assignment_id = $1 AND student_id = $2
    ORDER BY submitted_at DESC
  `, [assignmentId, studentId]);
  return result.rows.map((row) => ({
    id: row.id,
    originalFilename: row.original_filename,
    mimeType: row.mime_type,
    sizeBytes: row.size_bytes,
    submittedAt: row.submitted_at,
    isLatest: row.is_latest,
  }));
}

/**
 * Pengumpulan sekali (Fase 2A): jawaban teks dan/atau file. Kiriman kedua → 409 ALREADY_SUBMITTED,
 * dijamin atomik oleh indeks unik `uq_submission_latest` (kiriman lama tidak pernah dimatikan `is_latest`-nya).
 */
async function uploadSubmission(studentId, assignmentId, { answerText, file }, ipAddress) {
  const text = answerText && answerText.trim() ? answerText : null;
  if (!text && !file) {
    throw publicError(400, 'SUBMISSION_EMPTY', 'Isi jawaban atau pilih file terlebih dahulu.');
  }
  if (file) validateUpload(file, SUBMISSION_KINDS);
  const owned = await memberAssignment(studentId, assignmentId, ipAddress);
  if (new Date(owned.deadline) <= new Date()) {
    throw publicError(400, 'DEADLINE_PASSED', 'Pengumpulan ditolak karena deadline telah lewat.');
  }
  const alreadySubmitted = () => publicError(409, 'ALREADY_SUBMITTED', 'Tugas ini sudah dikumpulkan dan tidak dapat dikirim ulang.');
  const existing = await query('SELECT 1 FROM assignment_submissions WHERE assignment_id = $1 AND student_id = $2 LIMIT 1', [assignmentId, studentId]);
  if (existing.rowCount) throw alreadySubmitted();

  const stored = file ? {
    filename: `${crypto.randomUUID()}${path.extname(file.originalname).toLowerCase()}`,
    sha256: crypto.createHash('sha256').update(file.buffer).digest('hex'),
  } : null;
  const storedPath = stored && path.resolve(__dirname, '../../../uploads', stored.filename);

  const client = await pool.connect();
  let written = false;
  let submittedAt;
  try {
    await client.query('BEGIN');
    try {
      const inserted = await client.query(`
        INSERT INTO assignment_submissions
          (assignment_id, student_id, answer_text, original_filename, stored_filename, mime_type, size_bytes, sha256, is_latest)
        VALUES ($1, $2, $3, $4, $5, $6, $7, $8, true) RETURNING submitted_at
      `, [assignmentId, studentId, text, file?.originalname ?? null, stored?.filename ?? null,
        file?.mimetype ?? null, file?.size ?? null, stored?.sha256 ?? null]);
      submittedAt = inserted.rows[0].submitted_at;
    } catch (error) {
      if (error.code === '23505') throw alreadySubmitted();
      throw error;
    }
    if (stored) {
      await fs.mkdir(path.dirname(storedPath), { recursive: true });
      await fs.writeFile(storedPath, file.buffer);
      written = true;
    }
    await client.query(`INSERT INTO audit_logs (user_id, action, entity_type, entity_id, ip_address, metadata)
      VALUES ($1, 'SUBMISSION_UPLOADED', 'assignment', $2, $3, $4::jsonb)`,
    [studentId, assignmentId, ipAddress, JSON.stringify({ hasAnswer: Boolean(text), hasFile: Boolean(file) })]);
    await client.query('COMMIT');
  } catch (error) {
    await client.query('ROLLBACK');
    if (written) await fs.rm(storedPath, { force: true });
    throw error;
  } finally {
    client.release();
  }

  return {
    answerText: text,
    file: file ? { filename: file.originalname, sizeBytes: file.size } : null,
    submittedAt,
  };
}

module.exports = {
  getHomeAssignments, getClasses, getClassDetail, getAssignmentDetail, downloadAttachment, getSubmissionHistory, uploadSubmission,
};
