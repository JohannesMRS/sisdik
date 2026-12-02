const { query } = require('../../config/db');
const { publicError } = require('../../middlewares/authenticate');
const { withTransaction, mapUniqueViolation, adminAudit, notFound } = require('./helpers');

const TAKEN_MESSAGE = 'Kode atau nama program studi sudah dipakai.';

function toStudyProgram(row) {
  return { id: row.id, code: row.code, name: row.name };
}

async function listStudyPrograms() {
  const result = await query(`
    SELECT sp.id, sp.code, sp.name,
           (SELECT COUNT(*) FROM students s WHERE s.study_program_id = sp.id) AS student_count,
           (SELECT COUNT(*) FROM courses c WHERE c.study_program_id = sp.id) AS course_count
    FROM study_programs sp
    ORDER BY sp.code
  `);
  return result.rows.map((row) => ({
    ...toStudyProgram(row),
    studentCount: Number(row.student_count),
    courseCount: Number(row.course_count),
  }));
}

async function createStudyProgram(adminId, { code, name }, ipAddress) {
  return withTransaction(async (client) => {
    const result = await client.query(
      'INSERT INTO study_programs (code, name) VALUES ($1, $2) RETURNING id, code, name',
      [code, name],
    ).catch((error) => mapUniqueViolation(error, 'STUDY_PROGRAM_TAKEN', TAKEN_MESSAGE));
    const program = toStudyProgram(result.rows[0]);
    await adminAudit(client, {
      adminId, action: 'ADMIN_STUDY_PROGRAM_CREATED', entityType: 'study_program', entityId: program.id, ipAddress, metadata: { code, name },
    });
    return program;
  });
}

async function updateStudyProgram(adminId, id, { code, name }, ipAddress) {
  return withTransaction(async (client) => {
    const result = await client.query(
      'UPDATE study_programs SET code = $2, name = $3, updated_at = now() WHERE id = $1 RETURNING id, code, name',
      [id, code, name],
    ).catch((error) => mapUniqueViolation(error, 'STUDY_PROGRAM_TAKEN', TAKEN_MESSAGE));
    if (!result.rows[0]) throw notFound();
    await adminAudit(client, {
      adminId, action: 'ADMIN_STUDY_PROGRAM_UPDATED', entityType: 'study_program', entityId: id, ipAddress, metadata: { code, name },
    });
    return toStudyProgram(result.rows[0]);
  });
}

async function deleteStudyProgram(adminId, id, ipAddress) {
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
