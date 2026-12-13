/**
 * Akun admin prodi, dikelola admin jurusan. Admin jurusan lain dan diri sendiri tidak bisa dikelola lewat API (404).
 */
const { query } = require('../../config/db');
const { hashPassword } = require('../../utils/password');
const { withTransaction, mapUniqueViolation, revokeUserCredentials, adminAudit, notFound } = require('./helpers');
const { publicError } = require('../../middlewares/authenticate');

const ADMIN_SELECT = `
  SELECT u.id, u.identifier, u.is_active, a.full_name, a.scope,
         sp.id AS program_id, sp.code AS program_code, sp.name AS program_name
  FROM users u JOIN admins a ON a.user_id = u.id
  LEFT JOIN study_programs sp ON sp.id = a.study_program_id`;

function toAdmin(row) {
  return {
    id: row.id,
    identifier: row.identifier,
    name: row.full_name,
    scope: row.scope,
    studyProgram: row.program_id ? { id: row.program_id, code: row.program_code, name: row.program_name } : null,
    isActive: row.is_active,
  };
}

async function listAdmins() {
  const result = await query(`${ADMIN_SELECT} ORDER BY a.scope, sp.code NULLS FIRST, a.full_name`);
  return result.rows.map(toAdmin);
}

async function fetchAdmin(run, id) {
  const result = await run(`${ADMIN_SELECT} WHERE u.id = $1`, [id]);
  return toAdmin(result.rows[0]);
}

async function assertProgram(client, studyProgramId) {
  const result = await client.query('SELECT 1 FROM study_programs WHERE id = $1 FOR SHARE', [studyProgramId]);
  if (!result.rows[0]) {
    throw publicError(400, 'VALIDATION_ERROR', 'Data permintaan tidak valid.', [{ field: 'studyProgramId', message: 'Program studi tidak ditemukan.' }]);
  }
}

async function createAdmin({ adminId }, { identifier, fullName, studyProgramId }, ipAddress) {
  return withTransaction(async (client) => {
    await assertProgram(client, studyProgramId);
    const passwordHash = await hashPassword(identifier);
    const inserted = await client.query(
      "INSERT INTO users (identifier, role, password_hash, must_change_password) VALUES ($1, 'admin', $2, true) RETURNING id",
      [identifier, passwordHash],
    ).catch((error) => mapUniqueViolation(error, 'IDENTIFIER_TAKEN', 'NIM/NIP sudah dipakai akun lain.'));
    const userId = inserted.rows[0].id;
    await client.query(
      "INSERT INTO admins (user_id, full_name, scope, study_program_id) VALUES ($1, $2, 'study_program', $3)",
      [userId, fullName, studyProgramId],
    );
    await adminAudit(client, { adminId, action: 'ADMIN_SCOPE_ACCOUNT_CREATED', entityType: 'user', entityId: userId, ipAddress, metadata: { studyProgramId } });
    return fetchAdmin((text, params) => client.query(text, params), userId);
  });
}

/** Hanya admin prodi yang bisa dikelola; diri sendiri dan admin jurusan → 404. */
async function lockProgramAdmin(client, adminId, id) {
  if (id === adminId) throw notFound();
  const result = await client.query(
    `SELECT u.id, u.identifier FROM users u JOIN admins a ON a.user_id = u.id
     WHERE u.id = $1 AND a.scope = 'study_program' FOR UPDATE OF u`,
    [id],
  );
  if (!result.rows[0]) throw notFound();
  return result.rows[0];
}

async function updateAdmin({ adminId }, id, { fullName, studyProgramId }, ipAddress) {
  return withTransaction(async (client) => {
    await lockProgramAdmin(client, adminId, id);
    if (studyProgramId) await assertProgram(client, studyProgramId);
    await client.query(
      'UPDATE admins SET full_name = COALESCE($2, full_name), study_program_id = COALESCE($3, study_program_id) WHERE user_id = $1',
      [id, fullName ?? null, studyProgramId ?? null],
    );
    await adminAudit(client, { adminId, action: 'ADMIN_SCOPE_ACCOUNT_UPDATED', entityType: 'user', entityId: id, ipAddress, metadata: { fields: Object.entries({ fullName, studyProgramId }).filter(([, value]) => value !== undefined).map(([key]) => key) },
    });
    return fetchAdmin((text, params) => client.query(text, params), id);
  });
}

async function setAdminActive({ adminId }, id, isActive, ipAddress) {
  return withTransaction(async (client) => {
    await lockProgramAdmin(client, adminId, id);
    await client.query('UPDATE users SET is_active = $2, updated_at = now() WHERE id = $1', [id, isActive]);
    if (!isActive) await revokeUserCredentials(client, id);
    await adminAudit(client, {
      adminId, action: isActive ? 'ADMIN_SCOPE_ACCOUNT_ACTIVATED' : 'ADMIN_SCOPE_ACCOUNT_DEACTIVATED', entityType: 'user', entityId: id, ipAddress,
    });
    return { id, isActive };
  });
}

async function resetAdminPassword({ adminId }, id, ipAddress) {
  return withTransaction(async (client) => {
    const target = await lockProgramAdmin(client, adminId, id);
    const passwordHash = await hashPassword(target.identifier);
    await client.query('UPDATE users SET password_hash = $2, must_change_password = true, updated_at = now() WHERE id = $1', [id, passwordHash]);
    await revokeUserCredentials(client, id);
    await client.query("INSERT INTO password_histories (user_id, change_type) VALUES ($1, 'admin_reset')", [id]);
    await adminAudit(client, { adminId, action: 'ADMIN_SCOPE_ACCOUNT_PASSWORD_RESET', entityType: 'user', entityId: id, ipAddress });
    return null;
  });
}

module.exports = { listAdmins, createAdmin, updateAdmin, setAdminActive, resetAdminPassword };
