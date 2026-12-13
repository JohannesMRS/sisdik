/**
 * Import mahasiswa massal dari CSV. Pratinjau (dryRun) tidak menyimpan; simpan bersifat semua-atau-tidak.
 * Password awal = NIM dan wajib diganti; rombel yang belum ada dibuat otomatis.
 */
const { query } = require('../../config/db');
const { publicError } = require('../../middlewares/authenticate');
const { hashPassword } = require('../../utils/password');
const { classGroupName } = require('../../utils/semester');
const { withTransaction, adminAudit, notFound } = require('./helpers');
const { syncStudentToGroupClasses } = require('./classes.service');
const { resolveTargetProgram } = require('./scope');
const { parseStudentCsv } = require('./studentImport');

const invalid = (details, message = 'File import berisi kesalahan. Perbaiki lalu unggah ulang.') => publicError(400, 'IMPORT_INVALID', message, details);
const groupKey = (cohortYear, section) => `${cohortYear}-${section}`;

async function importStudents(scope, buffer, { studyProgramId: bodyProgramId, dryRun }, ipAddress) {
  const studyProgramId = resolveTargetProgram(scope, bodyProgramId);
  const program = (await query('SELECT code FROM study_programs WHERE id = $1', [studyProgramId])).rows[0];
  if (!program) throw notFound();

  if (!buffer?.length) throw invalid([{ line: 0, field: 'file', message: 'File CSV wajib dipilih.' }]);
  const { rows, errors } = parseStudentCsv(buffer.toString('utf8'));
  if (errors.length) throw invalid(errors);

  const lineOf = new Map(rows.map((row) => [row.nim, row.line]));
  const taken = await query('SELECT identifier FROM users WHERE identifier = ANY($1::text[])', [[...lineOf.keys()]]);
  if (taken.rows.length) {
    throw invalid(taken.rows
      .map((row) => ({ line: lineOf.get(row.identifier), field: 'nim', message: 'NIM sudah dipakai akun lain.' }))
      .sort((a, b) => a.line - b.line));
  }

  const existing = await query('SELECT id, cohort_year, section FROM class_groups WHERE study_program_id = $1', [studyProgramId]);
  const groupIds = new Map(existing.rows.map((row) => [groupKey(row.cohort_year, row.section), row.id]));
  const newGroups = [...new Map(rows
    .filter((row) => !groupIds.has(groupKey(row.cohortYear, row.section)))
    .map((row) => [groupKey(row.cohortYear, row.section), { cohortYear: row.cohortYear, section: row.section }])).values()];
  const summary = {
    total: rows.length,
    classGroupsCreated: newGroups.map((group) => classGroupName(program.code, null, group.section, group.cohortYear)),
    errors: [],
  };
  if (dryRun) return { ...summary, created: 0 };

  // Hash di luar transaksi agar kunci database tidak tertahan selama Argon2 berjalan.
  const hashes = [];
  for (const row of rows) hashes.push(await hashPassword(row.nim));

  return withTransaction(async (client) => {
    for (const group of newGroups) {
      const inserted = await client.query(
        `INSERT INTO class_groups (study_program_id, cohort_year, section) VALUES ($1, $2, $3)
         ON CONFLICT (study_program_id, cohort_year, section) DO UPDATE SET updated_at = now() RETURNING id`,
        [studyProgramId, group.cohortYear, group.section],
      );
      groupIds.set(groupKey(group.cohortYear, group.section), inserted.rows[0].id);
    }
    for (const [index, row] of rows.entries()) {
      const user = await client.query(
        "INSERT INTO users (identifier, role, password_hash, must_change_password) VALUES ($1, 'student', $2, true) RETURNING id",
        [row.nim, hashes[index]],
      ).catch((error) => {
        if (error.code === '23505') throw invalid([{ line: row.line, field: 'nim', message: 'NIM sudah dipakai akun lain.' }]);
        throw error;
      });
      await client.query(
        'INSERT INTO students (user_id, full_name, study_program_id, cohort_year, class_group_id) VALUES ($1, $2, $3, $4, $5)',
        [user.rows[0].id, row.fullName, studyProgramId, row.cohortYear, groupIds.get(groupKey(row.cohortYear, row.section))],
      );
      await syncStudentToGroupClasses(client, user.rows[0].id, groupIds.get(groupKey(row.cohortYear, row.section)));
    }
    await adminAudit(client, {
      adminId: scope.adminId, action: 'ADMIN_STUDENTS_IMPORTED', entityType: 'study_program', entityId: studyProgramId, ipAddress,
      metadata: { studyProgramId, count: rows.length },
    });
    return { ...summary, created: rows.length };
  });
}

module.exports = { importStudents };
