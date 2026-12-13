const { query } = require('../../config/db');
const { publicError } = require('../../middlewares/authenticate');
const { withTransaction, mapUniqueViolation, adminAudit, notFound } = require('./helpers');
const { programFilter } = require('./scope');

/** Masa studi normal mengikuti jenjang: D3 = 6 semester, D4 = 8 semester. */
const MAX_SEMESTER = { D3: 6, D4: 8 };
const PROGRAM_COLUMNS = 'id, code, name, degree_level, max_semester';

const TAKEN_MESSAGE = 'Kode atau nama program studi sudah dipakai.';

function toStudyProgram(row) {
  return { id: row.id, code: row.code, name: row.name, degreeLevel: row.degree_level, maxSemester: row.max_semester };
}

async function listStudyPrograms(scope) {
  const result = await query(`
    SELECT sp.id, sp.code, sp.name, sp.degree_level, sp.max_semester,
           (SELECT COUNT(*) FROM students s WHERE s.study_program_id = sp.id) AS student_count,
           (SELECT COUNT(*) FROM courses c WHERE c.study_program_id = sp.id) AS course_count
    FROM study_programs sp
    WHERE sp.department_id = $1 AND ($2::uuid IS NULL OR sp.id = $2)
    ORDER BY sp.code
  `, [scope.departmentId ?? await departmentOf(scope), programFilter(scope)]);
  return result.rows.map((row) => ({
    ...toStudyProgram(row),
    studentCount: Number(row.student_count),
    courseCount: Number(row.course_count),
  }));
}

/** Jurusan admin prodi diambil dari prodinya. */
async function departmentOf(scope) {
  const result = await query('SELECT department_id FROM study_programs WHERE id = $1', [scope.studyProgramId]);
  return result.rows[0]?.department_id ?? null;
}

async function createStudyProgram({ adminId, departmentId }, { code, name, degreeLevel }, ipAddress) {
  return withTransaction(async (client) => {
    const result = await client.query(
      `INSERT INTO study_programs (code, name, department_id, degree_level, max_semester)
       VALUES ($1, $2, $3, $4, $5) RETURNING ${PROGRAM_COLUMNS}`,
      [code, name, departmentId, degreeLevel, MAX_SEMESTER[degreeLevel]],
    ).catch((error) => mapUniqueViolation(error, 'STUDY_PROGRAM_TAKEN', TAKEN_MESSAGE));
    const program = toStudyProgram(result.rows[0]);
    await adminAudit(client, {
      adminId, action: 'ADMIN_STUDY_PROGRAM_CREATED', entityType: 'study_program', entityId: program.id, ipAddress, metadata: { code, name, degreeLevel },
    });
    return program;
  });
}

async function updateStudyProgram({ adminId }, id, { code, name, degreeLevel }, ipAddress) {
  return withTransaction(async (client) => {
    const result = await client.query(
      `UPDATE study_programs SET code = $2, name = $3, degree_level = $4, max_semester = $5, updated_at = now()
       WHERE id = $1 RETURNING ${PROGRAM_COLUMNS}`,
      [id, code, name, degreeLevel, MAX_SEMESTER[degreeLevel]],
    ).catch((error) => mapUniqueViolation(error, 'STUDY_PROGRAM_TAKEN', TAKEN_MESSAGE));
    if (!result.rows[0]) throw notFound();
    await adminAudit(client, {
      adminId, action: 'ADMIN_STUDY_PROGRAM_UPDATED', entityType: 'study_program', entityId: id, ipAddress, metadata: { code, name, degreeLevel },
    });
    return toStudyProgram(result.rows[0]);
  });
}

async function deleteStudyProgram({ adminId }, id, ipAddress) {
  return withTransaction(async (client) => {
    const found = await client.query('SELECT code FROM study_programs WHERE id = $1 FOR UPDATE', [id]);
    if (!found.rows[0]) throw notFound();
    const usage = await client.query(
      `SELECT EXISTS (SELECT 1 FROM students WHERE study_program_id = $1)
           OR EXISTS (SELECT 1 FROM courses WHERE study_program_id = $1) AS used`,
      [id],
    );
    if (usage.rows[0].used) {
      throw publicError(409, 'STUDY_PROGRAM_IN_USE', 'Program studi masih dipakai mahasiswa atau mata kuliah sehingga tidak bisa dihapus.');
    }
    await client.query('DELETE FROM study_programs WHERE id = $1', [id]);
    await adminAudit(client, {
      adminId, action: 'ADMIN_STUDY_PROGRAM_DELETED', entityType: 'study_program', entityId: id, ipAddress, metadata: { code: found.rows[0].code },
    });
    return null;
  });
}

module.exports = { listStudyPrograms, createStudyProgram, updateStudyProgram, deleteStudyProgram };
