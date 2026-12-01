const fs = require('fs/promises');
const path = require('path');
const crypto = require('crypto');
const { query } = require('../../config/db');
const { publicError } = require('../../middlewares/authenticate');
const { writeAudit } = require('../../utils/audit');

async function deniedAudit(lecturerId, ipAddress, entityType, entityId) {
  await writeAudit({ userId: lecturerId, action: 'ACCESS_DENIED', entityType, entityId, ipAddress });
}

async function getHomeAssignments(lecturerId) {
  const result = await query(`
    SELECT a.id, c.code AS course_code, c.name AS course_name, a.title, a.description,
           a.deadline, COUNT(DISTINCT s.id) AS submission_count
    FROM lecturer_courses lc
    JOIN courses c ON c.id = lc.course_id
    JOIN assignments a ON a.course_id = c.id AND a.created_by = $1
    LEFT JOIN assignment_submissions s ON s.assignment_id = a.id AND s.is_latest = true
    WHERE lc.lecturer_id = $1
    GROUP BY a.id, c.code, c.name
    ORDER BY a.deadline ASC
  `, [lecturerId]);
  return result.rows.map((row) => ({
    id: row.id,
    courseCode: row.course_code,
    courseName: row.course_name,
    title: row.title,
    description: row.description,
    deadline: row.deadline,
    submissionCount: Number(row.submission_count),
  }));
}

async function getCourses(lecturerId) {
  const result = await query(`
    SELECT c.id, c.code, c.name, c.credits, c.semester,
           COALESCE(json_agg(json_build_object(
             'dayOfWeek', cs.day_of_week,
             'startTime', cs.start_time,
             'endTime', cs.end_time,
             'room', cs.room
           ) ORDER BY cs.day_of_week, cs.start_time) FILTER (WHERE cs.id IS NOT NULL), '[]') AS schedules
    FROM lecturer_courses lc
    JOIN courses c ON c.id = lc.course_id
    LEFT JOIN course_schedules cs ON cs.course_id = c.id
    WHERE lc.lecturer_id = $1
    GROUP BY c.id
    ORDER BY c.semester, c.code
  `, [lecturerId]);
  return result.rows.map((row) => ({
    id: row.id,
    code: row.code,
    name: row.name,
    credits: row.credits,
    semester: row.semester,
    schedules: row.schedules,
  }));
}

async function getCourseAssignments(lecturerId, courseId, ipAddress) {
  const owned = await query(`
    SELECT c.id, c.code, c.name, c.credits, c.semester
    FROM lecturer_courses lc JOIN courses c ON c.id = lc.course_id
    WHERE lc.lecturer_id = $1 AND c.id = $2
  `, [lecturerId, courseId]);
  if (!owned.rows[0]) {
    await deniedAudit(lecturerId, ipAddress, 'course', courseId);
    throw publicError(404, 'NOT_FOUND', 'Mata kuliah tidak ditemukan.');
  }

  const [schedules, assignments] = await Promise.all([
    query('SELECT day_of_week, start_time, end_time, room FROM course_schedules WHERE course_id = $1 ORDER BY day_of_week, start_time', [courseId]),
    query(`
      SELECT a.id, a.title, a.description, a.deadline,
             COUNT(DISTINCT s.id) AS submission_count
      FROM assignments a
      LEFT JOIN assignment_submissions s ON s.assignment_id = a.id AND s.is_latest = true
      WHERE a.course_id = $1 AND a.created_by = $2
      GROUP BY a.id
      ORDER BY a.deadline ASC
    `, [courseId, lecturerId]),
  ]);

  return {
    ...owned.rows[0],
    schedules: schedules.rows.map((row) => ({ dayOfWeek: row.day_of_week, startTime: row.start_time, endTime: row.end_time, room: row.room })),
    assignments: assignments.rows.map((row) => ({ id: row.id, title: row.title, description: row.description, deadline: row.deadline, submissionCount: Number(row.submission_count) })),
  };
}

async function createAssignment(lecturerId, courseId, body, ipAddress) {
  const owned = await query(`
    SELECT c.id FROM lecturer_courses lc JOIN courses c ON c.id = lc.course_id
    WHERE lc.lecturer_id = $1 AND c.id = $2
  `, [lecturerId, courseId]);
  if (!owned.rows[0]) {
    await deniedAudit(lecturerId, ipAddress, 'course', courseId);
    throw publicError(404, 'NOT_FOUND', 'Mata kuliah tidak ditemukan.');
  }
  if (new Date(body.deadline) <= new Date()) throw publicError(400, 'INVALID_DEADLINE', 'Deadline harus di masa depan.');

  const result = await query(`
    INSERT INTO assignments (course_id, created_by, title, description, deadline)
    VALUES ($1, $2, $3, $4, $5) RETURNING id, title, description, deadline
  `, [courseId, lecturerId, body.title, body.description, body.deadline]);
  await writeAudit({ userId: lecturerId, action: 'ASSIGNMENT_CREATED', entityType: 'assignment', entityId: result.rows[0].id, ipAddress });
  return result.rows[0];
}

async function ownedAssignment(lecturerId, assignmentId) {
  return query(`
    SELECT a.id, a.course_id, a.title, a.description, a.deadline,
           c.code AS course_code, c.name AS course_name
    FROM assignments a
    JOIN courses c ON c.id = a.course_id
    JOIN lecturer_courses lc ON lc.course_id = a.course_id AND lc.lecturer_id = $1
    WHERE a.id = $2 AND a.created_by = $1
  `, [lecturerId, assignmentId]);
}

async function updateAssignment(lecturerId, assignmentId, body, ipAddress) {
  const owned = await ownedAssignment(lecturerId, assignmentId);
  if (!owned.rows[0]) {
    await deniedAudit(lecturerId, ipAddress, 'assignment', assignmentId);
    throw publicError(404, 'NOT_FOUND', 'Tugas tidak ditemukan.');
  }
  if (new Date(body.deadline) <= new Date()) throw publicError(400, 'INVALID_DEADLINE', 'Deadline harus di masa depan.');

  const result = await query(`
    UPDATE assignments SET title = $1, description = $2, deadline = $3, updated_at = now()
    WHERE id = $4 RETURNING id, title, description, deadline
  `, [body.title, body.description, body.deadline, assignmentId]);
  await writeAudit({ userId: lecturerId, action: 'ASSIGNMENT_UPDATED', entityType: 'assignment', entityId: assignmentId, ipAddress });
  return result.rows[0];
}

async function deleteAssignment(lecturerId, assignmentId, ipAddress) {
  const owned = await ownedAssignment(lecturerId, assignmentId);
  if (!owned.rows[0]) {
    await deniedAudit(lecturerId, ipAddress, 'assignment', assignmentId);
    throw publicError(404, 'NOT_FOUND', 'Tugas tidak ditemukan.');
  }
  const submissions = await query('SELECT 1 FROM assignment_submissions WHERE assignment_id = $1 LIMIT 1', [assignmentId]);
  if (submissions.rows[0]) throw publicError(409, 'ASSIGNMENT_HAS_SUBMISSIONS', 'Tugas sudah memiliki pengumpulan dan tidak dapat dihapus.');

  await query('DELETE FROM assignments WHERE id = $1', [assignmentId]);
  await writeAudit({ userId: lecturerId, action: 'ASSIGNMENT_DELETED', entityType: 'assignment', entityId: assignmentId, ipAddress });
  return null;
}

async function getSubmissions(lecturerId, assignmentId, ipAddress) {
  const owned = await ownedAssignment(lecturerId, assignmentId);
  if (!owned.rows[0]) {
    await deniedAudit(lecturerId, ipAddress, 'assignment', assignmentId);
    throw publicError(404, 'NOT_FOUND', 'Tugas tidak ditemukan.');
  }
  const result = await query(`
    SELECT s.id, s.original_filename, s.mime_type, s.size_bytes, s.submitted_at,
           s.is_latest, u.identifier AS nim, st.full_name
    FROM assignment_submissions s
    JOIN users u ON u.id = s.student_id
    JOIN students st ON st.user_id = s.student_id
    JOIN student_courses sc ON sc.student_id = s.student_id AND sc.course_id = $2
    WHERE s.assignment_id = $1
    ORDER BY s.submitted_at DESC
  `, [assignmentId, owned.rows[0].course_id]);
  return {
    assignment: {
      id: owned.rows[0].id,
      courseId: owned.rows[0].course_id,
      title: owned.rows[0].title,
      description: owned.rows[0].description,
      courseCode: owned.rows[0].course_code,
      courseName: owned.rows[0].course_name,
      deadline: owned.rows[0].deadline,
    },
    submissions: result.rows.map((row) => ({
      id: row.id,
      studentName: row.full_name,
      nim: row.nim,
      originalFilename: row.original_filename,
      mimeType: row.mime_type,
      sizeBytes: row.size_bytes,
      submittedAt: row.submitted_at,
      isLatest: row.is_latest,
      status: 'Sudah dikumpulkan',
    })),
  };
}

async function downloadSubmission(lecturerId, submissionId, ipAddress) {
  const result = await query(`
    SELECT s.id, s.original_filename, s.mime_type, s.stored_filename, s.sha256,
           s.assignment_id, a.course_id
    FROM assignment_submissions s
    JOIN assignments a ON a.id = s.assignment_id
    JOIN lecturer_courses lc ON lc.course_id = a.course_id AND lc.lecturer_id = $1
    JOIN student_courses sc ON sc.course_id = a.course_id AND sc.student_id = s.student_id
    WHERE s.id = $2
  `, [lecturerId, submissionId]);
  if (!result.rows[0]) {
    await deniedAudit(lecturerId, ipAddress, 'submission', submissionId);
    throw publicError(404, 'NOT_FOUND', 'File pengumpulan tidak ditemukan.');
  }

  const row = result.rows[0];
  const storedPath = path.resolve(__dirname, '../../../uploads', row.stored_filename);
  let buffer;
  try { buffer = await fs.readFile(storedPath); }
  catch (_) { throw publicError(404, 'FILE_NOT_FOUND', 'File pengumpulan tidak ditemukan.'); }

  const actualSha256 = crypto.createHash('sha256').update(buffer).digest('hex');
  if (actualSha256 !== row.sha256) throw publicError(500, 'FILE_INTEGRITY_ERROR', 'File gagal diverifikasi integritasnya.');

  await writeAudit({ userId: lecturerId, action: 'SUBMISSION_DOWNLOADED', entityType: 'submission', entityId: submissionId, ipAddress });
  return { buffer, originalFilename: row.original_filename, mimeType: row.mime_type };
}

module.exports = {
  getHomeAssignments,
  getCourses,
  getCourseAssignments,
  createAssignment,
  updateAssignment,
  deleteAssignment,
  getSubmissions,
  downloadSubmission,
};
