const { query } = require('../../config/db');
const { publicError } = require('../../middlewares/authenticate');
const { withTransaction, mapUniqueViolation, adminAudit, notFound } = require('./helpers');
const { programFilter, isProgramAdmin, deniedNotFound, forbidden } = require('./scope');
const { classesOfCourse } = require('./classes.service');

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
  (SELECT COUNT(*) FROM classes k WHERE k.course_id = c.id) AS class_count,
  (SELECT COUNT(DISTINCT cl.lecturer_id) FROM class_lecturers cl JOIN classes k ON k.id = cl.class_id WHERE k.course_id = c.id) AS lecturer_count,
  (SELECT COUNT(DISTINCT m.student_id) FROM class_members m JOIN classes k ON k.id = m.class_id
    WHERE k.course_id = c.id AND m.removed_at IS NULL) AS student_count`;

function toCourse(row) {
  return {
    id: row.id,
    code: row.code,
    name: row.name,
    credits: row.credits,
    semester: row.semester,
    studyProgram: row.program_id ? { id: row.program_id, code: row.program_code, name: row.program_name } : null,
    classCount: Number(row.class_count),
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
  return { ...course, locked: await isLocked(query, id), classes: await classesOfCourse(id) };
}

/** MK terkunci (semester/prodi tidak boleh diubah) bila sudah dibuka sebagai kelas. */
async function isLocked(run, id) {
  const result = await run(
    'SELECT EXISTS (SELECT 1 FROM classes WHERE course_id = $1) AS locked',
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
      throw publicError(409, 'COURSE_IN_USE', 'Semester dan prodi terkunci karena mata kuliah sudah dibuka sebagai kelas.');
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
    if (await isLocked((text, params) => client.query(text, params), id)) {
      throw publicError(409, 'COURSE_IN_USE', 'Mata kuliah sudah dibuka sebagai kelas sehingga tidak bisa dihapus.');
    }
    await client.query('DELETE FROM courses WHERE id = $1', [id]);
    await adminAudit(client, {
      adminId, action: 'ADMIN_COURSE_DELETED', entityType: 'course', entityId: id, ipAddress, metadata: { code: current.rows[0].code },
    });
    return null;
  });
}

module.exports = { listCourses, getCourse, createCourse, updateCourse, deleteCourse };
