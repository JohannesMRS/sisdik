/**
 * Jabatan dosen (Kajur, Sekjur, Kaprodi, Kalab). Dosen tetap role lecturer; jabatan membuka hak tambahan di fase berikutnya.
 * Kajur/Sekjur bercakupan jurusan; Kaprodi/Kalab bercakupan prodi. Satu pejabat aktif per jabatan per cakupan.
 */
const { query } = require('../../config/db');
const { publicError } = require('../../middlewares/authenticate');
const { withTransaction, adminAudit, notFound } = require('./helpers');

const DEPARTMENT_POSITIONS = ['kajur', 'sekjur'];

const POSITION_SELECT = `
  SELECT lp.id, lp.position, lp.lecturer_id, l.full_name AS lecturer_name, u.identifier AS nip,
         d.id AS department_id, d.code AS department_code, d.name AS department_name,
         sp.id AS program_id, sp.code AS program_code, sp.name AS program_name,
         to_char(lp.starts_on, 'YYYY-MM-DD') AS starts_on, to_char(lp.ends_on, 'YYYY-MM-DD') AS ends_on
  FROM lecturer_positions lp
  JOIN lecturers l ON l.user_id = lp.lecturer_id
  JOIN users u ON u.id = lp.lecturer_id
  LEFT JOIN departments d ON d.id = lp.department_id
  LEFT JOIN study_programs sp ON sp.id = lp.study_program_id`;

function toPosition(row) {
  return {
    id: row.id,
    position: row.position,
    lecturer: { id: row.lecturer_id, name: row.lecturer_name, nip: row.nip },
    department: row.department_id ? { id: row.department_id, code: row.department_code, name: row.department_name } : null,
    studyProgram: row.program_id ? { id: row.program_id, code: row.program_code, name: row.program_name } : null,
    startsOn: row.starts_on,
    endsOn: row.ends_on,
  };
}

async function listPositions({ active }) {
  const result = await query(
    `${POSITION_SELECT} WHERE (NOT $1::boolean OR lp.ends_on IS NULL)
     ORDER BY lp.ends_on DESC NULLS FIRST, d.code NULLS LAST, sp.code, lp.position`,
    [active],
  );
  return result.rows.map(toPosition);
}

/** Jabatan aktif seorang dosen untuk detail dosen. */
async function activePositionsOf(lecturerId) {
  const result = await query(`${POSITION_SELECT} WHERE lp.lecturer_id = $1 AND lp.ends_on IS NULL ORDER BY lp.position`, [lecturerId]);
  return result.rows.map((row) => ({ id: row.id, position: row.position, scopeName: row.department_name ?? row.program_name }));
}

const validationError = (field, message) => publicError(400, 'VALIDATION_ERROR', 'Data permintaan tidak valid.', [{ field, message }]);

async function assignPosition({ adminId, departmentId }, { lecturerId, position, studyProgramId }, ipAddress) {
  const isDepartment = DEPARTMENT_POSITIONS.includes(position);
  if (!isDepartment && !studyProgramId) throw validationError('studyProgramId', 'Program studi wajib untuk Kaprodi/Kalab.');
  return withTransaction(async (client) => {
    const lecturer = await client.query('SELECT 1 FROM users u JOIN lecturers l ON l.user_id = u.id WHERE u.id = $1 AND u.is_active', [lecturerId]);
    if (!lecturer.rows[0]) throw validationError('lecturerId', 'Dosen tidak ditemukan atau nonaktif.');
    if (!isDepartment) {
      const program = await client.query('SELECT 1 FROM study_programs WHERE id = $1 AND department_id = $2', [studyProgramId, departmentId]);
      if (!program.rows[0]) throw validationError('studyProgramId', 'Program studi tidak ditemukan.');
    }
    const inserted = await client.query(
      `INSERT INTO lecturer_positions (lecturer_id, position, department_id, study_program_id)
       VALUES ($1, $2, $3, $4) RETURNING id`,
      [lecturerId, position, isDepartment ? departmentId : null, isDepartment ? null : studyProgramId],
    ).catch((error) => {
      if (error.code === '23505') throw publicError(409, 'POSITION_OCCUPIED', 'Jabatan ini masih terisi. Akhiri jabatan sebelumnya terlebih dahulu.');
      throw error;
    });
    const { id } = inserted.rows[0];
    await adminAudit(client, { adminId, action: 'ADMIN_POSITION_ASSIGNED', entityType: 'lecturer_position', entityId: id, ipAddress, metadata: { lecturerId, position } });
    return toPosition((await client.query(`${POSITION_SELECT} WHERE lp.id = $1`, [id])).rows[0]);
  });
}

async function endPosition({ adminId }, id, { endsOn }, ipAddress) {
  return withTransaction(async (client) => {
    const current = await client.query('SELECT ends_on FROM lecturer_positions WHERE id = $1 FOR UPDATE', [id]);
    if (!current.rows[0]) throw notFound();
    if (current.rows[0].ends_on) throw publicError(409, 'POSITION_ENDED', 'Jabatan ini sudah berakhir.');
    await client.query('UPDATE lecturer_positions SET ends_on = COALESCE($2::date, current_date) WHERE id = $1', [id, endsOn ?? null]);
    await adminAudit(client, { adminId, action: 'ADMIN_POSITION_ENDED', entityType: 'lecturer_position', entityId: id, ipAddress });
    return toPosition((await client.query(`${POSITION_SELECT} WHERE lp.id = $1`, [id])).rows[0]);
  });
}

module.exports = { listPositions, activePositionsOf, assignPosition, endPosition };
