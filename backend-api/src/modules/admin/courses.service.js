const { query } = require('../../config/db');
const { publicError } = require('../../middlewares/authenticate');
const { withTransaction, mapUniqueViolation, adminAudit, notFound } = require('./helpers');
const { programFilter, isProgramAdmin, deniedNotFound, forbidden } = require('./scope');

/** MK terlihat oleh admin prodi bila milik prodinya atau MK Umum. */
const VISIBLE = '($2::uuid IS NULL OR c.study_program_id IS NULL OR c.study_program_id = $2)';

/**
 * Admin prodi hanya boleh mengubah MK prodinya: MK Umum → 403, MK prodi lain → 404.
 * `programId` = prodi MK saat ini atau prodi tujuan (null = MK Umum).
 */
async function assertCourseWritable(scope, programId, courseId = null) {
  if (!isProgramAdmin(scope)) return;
  if (programId === null) throw forbidden();
  if (programId !== scope.studyProgramId) throw await deniedNotFound(scope, 'course', courseId);
}

const COURSE_COLUMNS = `
  c.id, c.code, c.name, c.credits, c.semester,
  sp.id AS program_id, sp.code AS program_code, sp.name AS program_name,
  (SELECT COUNT(*) FROM lecturer_courses lc WHERE lc.course_id = c.id) AS lecturer_count,
  (SELECT COUNT(*) FROM student_courses sc WHERE sc.course_id = c.id) AS student_count`;

function toCourse(row) {
  return {
    id: row.id,
    code: row.code,
    name: row.name,
    credits: row.credits,
    semester: row.semester,
    studyProgram: row.program_id ? { id: row.program_id, code: row.program_code, name: row.program_name } : null,
    lecturerCount: Number(row.lecturer_count),
    studentCount: Number(row.student_count),
  };
}

async function fetchCourse(run, id, scope = null) {
  const result = await run(
    `SELECT ${COURSE_COLUMNS} FROM courses c LEFT JOIN study_programs sp ON sp.id = c.study_program_id
     WHERE c.id = $1 AND ${VISIBLE}`,
    [id, programFilter(scope)],
  );
  return result.rows[0] ? toCourse(result.rows[0]) : null;
}

async function listCourses(scope, { semester, studyProgramId }) {
  const result = await query(
    `SELECT ${COURSE_COLUMNS}
     FROM courses c LEFT JOIN study_programs sp ON sp.id = c.study_program_id
     WHERE ($1::smallint IS NULL OR c.semester = $1)
       AND ${VISIBLE}
       AND ($3::uuid IS NULL OR c.study_program_id = $3)
     ORDER BY c.semester, c.code`,
    [semester ?? null, programFilter(scope), studyProgramId ?? null],
  );
  return result.rows.map(toCourse);
}

async function getCourse(scope, id) {
  const course = await fetchCourse(query, id, scope);
  if (!course) throw isProgramAdmin(scope) ? await deniedNotFound(scope, 'course', id) : notFound();
  const lecturers = await query(
    `SELECT u.id, l.full_name, u.identifier, u.is_active
     FROM lecturer_courses lc JOIN lecturers l ON l.user_id = lc.lecturer_id JOIN users u ON u.id = l.user_id
     WHERE lc.course_id = $1 ORDER BY l.full_name`,
    [id],
  );
  const locked = await isLocked(query, id);
  return {
    ...course,
    locked,
    lecturers: lecturers.rows.map((row) => ({ id: row.id, name: row.full_name, nip: row.identifier, isActive: row.is_active })),
  };
}

/** MK terkunci (semester/prodi tidak boleh diubah) bila sudah diambil mahasiswa atau punya tugas. */
async function isLocked(run, id) {
  const result = await run(
    `SELECT EXISTS (SELECT 1 FROM student_courses WHERE course_id = $1)
         OR EXISTS (SELECT 1 FROM assignments WHERE course_id = $1) AS locked`,
    [id],
  );
  return result.rows[0].locked;
}

async function assertStudyProgramExists(client, studyProgramId) {
  if (studyProgramId === null) return;
  // FOR SHARE: prodi tidak bisa dihapus bersamaan sebelum transaksi ini selesai.
  const result = await client.query('SELECT 1 FROM study_programs WHERE id = $1 FOR SHARE', [studyProgramId]);
  if (!result.rows[0]) {
    throw publicError(400, 'VALIDATION_ERROR', 'Data permintaan tidak valid.', [{ field: 'studyProgramId', message: 'Program studi tidak ditemukan.' }]);
  }
}

const CODE_TAKEN = ['COURSE_CODE_TAKEN', 'Kode mata kuliah sudah dipakai.'];

async function createCourse(scope, body, ipAddress) {
  const { adminId } = scope;
  await assertCourseWritable(scope, body.studyProgramId);
  return withTransaction(async (client) => {
    await assertStudyProgramExists(client, body.studyProgramId);
    const result = await client.query(
      `INSERT INTO courses (code, name, credits, semester, study_program_id) VALUES ($1, $2, $3, $4, $5) RETURNING id`,
      [body.code, body.name, body.credits, body.semester, body.studyProgramId],
    ).catch((error) => mapUniqueViolation(error, ...CODE_TAKEN));
    const courseId = result.rows[0].id;
    await adminAudit(client, {
      adminId, action: 'ADMIN_COURSE_CREATED', entityType: 'course', entityId: courseId, ipAddress, metadata: { code: body.code },
    });
    return fetchCourse((text, params) => client.query(text, params), courseId);
  });
}

/** Kunci MK dan pastikan admin boleh mengubahnya; 404 bila tidak ada. */
async function lockWritableCourse(client, scope, id, columns = 'semester, study_program_id') {
  const current = await client.query(`SELECT ${columns}, study_program_id AS owner_program FROM courses WHERE id = $1 FOR UPDATE`, [id]);
  if (!current.rows[0]) throw notFound();
  await assertCourseWritable(scope, current.rows[0].owner_program, id);
  return current.rows[0];
}

async function updateCourse(scope, id, body, ipAddress) {
  const { adminId } = scope;
  return withTransaction(async (client) => {
    const run = (text, params) => client.query(text, params);
    const current = { rows: [await lockWritableCourse(client, scope, id)] };
    await assertCourseWritable(scope, body.studyProgramId, id);
    await assertStudyProgramExists(client, body.studyProgramId);
    const { semester, study_program_id: programId } = current.rows[0];
    const movesGroup = semester !== body.semester || (programId ?? null) !== body.studyProgramId;
    if (movesGroup && await isLocked(run, id)) {
      throw publicError(409, 'COURSE_IN_USE', 'Semester dan prodi terkunci karena mata kuliah sudah dipakai mahasiswa atau punya tugas.');
    }
    await client.query(
      'UPDATE courses SET code = $2, name = $3, credits = $4, semester = $5, study_program_id = $6 WHERE id = $1',
      [id, body.code, body.name, body.credits, body.semester, body.studyProgramId],
    ).catch((error) => mapUniqueViolation(error, ...CODE_TAKEN));
    await adminAudit(client, {
      adminId, action: 'ADMIN_COURSE_UPDATED', entityType: 'course', entityId: id, ipAddress, metadata: { code: body.code },
    });
    return fetchCourse(run, id);
  });
}

async function deleteCourse(scope, id, ipAddress) {
  const { adminId } = scope;
  return withTransaction(async (client) => {
    const current = { rows: [await lockWritableCourse(client, scope, id, 'code')] };
    const tasks = await client.query('SELECT 1 FROM assignments WHERE course_id = $1 LIMIT 1', [id]);
    if (tasks.rows[0]) {
      throw publicError(409, 'COURSE_HAS_ASSIGNMENTS', 'Mata kuliah sudah punya tugas sehingga tidak bisa dihapus.');
    }
    await client.query('DELETE FROM courses WHERE id = $1', [id]);
    await adminAudit(client, {
      adminId, action: 'ADMIN_COURSE_DELETED', entityType: 'course', entityId: id, ipAddress, metadata: { code: current.rows[0].code },
    });
    return null;
  });
}

async function assignLecturer(scope, courseId, lecturerId, ipAddress) {
  const { adminId } = scope;
  return withTransaction(async (client) => {
    await lockWritableCourse(client, scope, courseId, 'id');
    const lecturer = await client.query(
      "SELECT u.is_active FROM users u JOIN lecturers l ON l.user_id = u.id WHERE u.id = $1 AND u.role = 'lecturer'",
      [lecturerId],
    );
    if (!lecturer.rows[0]) throw notFound();
    if (!lecturer.rows[0].is_active) throw publicError(400, 'LECTURER_INACTIVE', 'Dosen nonaktif tidak bisa ditambahkan.');
    const inserted = await client.query(
      'INSERT INTO lecturer_courses (lecturer_id, course_id) VALUES ($1, $2) ON CONFLICT DO NOTHING RETURNING lecturer_id',
      [lecturerId, courseId],
    );
    if (!inserted.rows[0]) throw publicError(409, 'LECTURER_ALREADY_ASSIGNED', 'Dosen sudah mengampu mata kuliah ini.');
    await adminAudit(client, {
      adminId, action: 'ADMIN_LECTURER_ASSIGNED', entityType: 'course', entityId: courseId, ipAddress, metadata: { lecturerId },
    });
    return null;
  });
}

async function unassignLecturer(scope, courseId, lecturerId, ipAddress) {
  const { adminId } = scope;
  return withTransaction(async (client) => {
    await lockWritableCourse(client, scope, courseId, 'id');
    const link = await client.query(
      'SELECT 1 FROM lecturer_courses WHERE lecturer_id = $1 AND course_id = $2 FOR UPDATE',
      [lecturerId, courseId],
    );
    if (!link.rows[0]) throw notFound();
    const tasks = await client.query('SELECT 1 FROM assignments WHERE course_id = $1 AND created_by = $2 LIMIT 1', [courseId, lecturerId]);
    if (tasks.rows[0]) {
      throw publicError(409, 'LECTURER_HAS_ASSIGNMENTS', 'Dosen masih punya tugas di mata kuliah ini sehingga tidak bisa dilepas.');
    }
    await client.query('DELETE FROM lecturer_courses WHERE lecturer_id = $1 AND course_id = $2', [lecturerId, courseId]);
    await adminAudit(client, {
      adminId, action: 'ADMIN_LECTURER_UNASSIGNED', entityType: 'course', entityId: courseId, ipAddress, metadata: { lecturerId },
    });
    return null;
  });
}

module.exports = { listCourses, getCourse, createCourse, updateCourse, deleteCourse, assignLecturer, unassignLecturer };
