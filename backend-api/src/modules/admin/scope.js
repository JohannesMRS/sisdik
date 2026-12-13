/**
 * Cakupan admin: `department` (seluruh jurusan) atau `study_program` (satu prodi).
 * Data di luar cakupan dijawab 404 (+ audit ACCESS_DENIED); aksi khusus jurusan dijawab 403.
 */
const { query } = require('../../config/db');
const { publicError } = require('../../middlewares/authenticate');
const { writeAudit } = require('../../utils/audit');
const { notFound } = require('./helpers');

async function loadAdminScope(req, res, next) {
  try {
    const result = await query('SELECT scope, department_id, study_program_id FROM admins WHERE user_id = $1', [req.user.id]);
    const row = result.rows[0];
    if (!row) throw publicError(403, 'FORBIDDEN', 'Anda tidak memiliki hak akses untuk tindakan ini.');
    req.adminScope = {
      adminId: req.user.id,
      scope: row.scope,
      departmentId: row.department_id,
      studyProgramId: row.study_program_id,
      ipAddress: req.ip,
    };
    next();
  } catch (error) {
    next(error);
  }
}

const forbidden = () => publicError(403, 'FORBIDDEN', 'Anda tidak memiliki hak akses untuk tindakan ini.');

function requireDepartmentAdmin(req, res, next) {
  if (req.adminScope?.scope !== 'department') return next(forbidden());
  next();
}

const isProgramAdmin = (scope) => scope?.scope === 'study_program';

/** null = semua prodi jurusan; selain itu id prodi admin. */
function programFilter(scope) {
  return isProgramAdmin(scope) ? scope.studyProgramId : null;
}

/**
 * Prodi target untuk data baru. Admin prodi: selalu prodinya (prodi lain → 404).
 * Admin jurusan: wajib diisi (400).
 */
function resolveTargetProgram(scope, bodyStudyProgramId) {
  if (isProgramAdmin(scope)) {
    if (bodyStudyProgramId && bodyStudyProgramId !== scope.studyProgramId) throw notFound();
    return scope.studyProgramId;
  }
  if (!bodyStudyProgramId) {
    throw publicError(400, 'VALIDATION_ERROR', 'Data permintaan tidak valid.', [{ field: 'studyProgramId', message: 'Program studi wajib dipilih.' }]);
  }
  return bodyStudyProgramId;
}

/** Catat percobaan akses di luar cakupan lalu lempar 404. */
async function deniedNotFound(scope, entityType, entityId) {
  await writeAudit({ userId: scope.adminId, action: 'ACCESS_DENIED', entityType, entityId, ipAddress: scope.ipAddress });
  return notFound();
}

module.exports = {
  loadAdminScope, requireDepartmentAdmin, isProgramAdmin, programFilter, resolveTargetProgram, deniedNotFound, forbidden,
};
