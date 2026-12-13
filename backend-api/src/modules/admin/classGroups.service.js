/**
 * Rombel (mis. TRPL 2025-A). Nama tampilan "TRPL 3A" dihitung dari semester periode aktif, tidak disimpan.
 */
const { query } = require('../../config/db');
const { publicError } = require('../../middlewares/authenticate');
const { withTransaction, mapUniqueViolation, adminAudit, notFound } = require('./helpers');
const { programFilter, resolveTargetProgram, isProgramAdmin, deniedNotFound } = require('./scope');
const { computeSemester, semesterStatus, classGroupName, getActivePeriod } = require('../../utils/semester');

const EXISTS = ['CLASS_GROUP_EXISTS', 'Rombel dengan prodi, angkatan, dan kelas ini sudah ada.'];

const GROUP_SELECT = `
  SELECT cg.id, cg.cohort_year, cg.section, cg.study_program_id,
         sp.code AS program_code, sp.name AS program_name, sp.max_semester,
         l.user_id AS advisor_id, l.full_name AS advisor_name,
         (SELECT COUNT(*) FROM students s WHERE s.class_group_id = cg.id) AS student_count
  FROM class_groups cg
  JOIN study_programs sp ON sp.id = cg.study_program_id
  LEFT JOIN lecturers l ON l.user_id = cg.advisor_lecturer_id`;

function toClassGroup(row, period) {
  const semester = computeSemester(period, { cohortYear: row.cohort_year });
  return {
    id: row.id,
    studyProgram: { id: row.study_program_id, code: row.program_code, name: row.program_name },
    cohortYear: row.cohort_year,
    section: row.section,
    name: classGroupName(row.program_code, semester, row.section, row.cohort_year),
    semester,
    semesterStatus: semesterStatus(semester, row.max_semester),
    advisor: row.advisor_id ? { id: row.advisor_id, name: row.advisor_name } : null,
    studentCount: Number(row.student_count),
  };
}

async function listClassGroups(scope, { studyProgramId, cohortYear }) {
  const period = await getActivePeriod(query);
  const result = await query(
    `${GROUP_SELECT}
     WHERE ($1::uuid IS NULL OR cg.study_program_id = $1)
       AND ($2::uuid IS NULL OR cg.study_program_id = $2)
       AND ($3::smallint IS NULL OR cg.cohort_year = $3)
     ORDER BY sp.code, cg.cohort_year DESC, cg.section`,
    [programFilter(scope), studyProgramId ?? null, cohortYear ?? null],
  );
  return result.rows.map((row) => toClassGroup(row, period));
}

async function fetchGroup(run, scope, id) {
  const result = await run(
    `${GROUP_SELECT} WHERE cg.id = $1 AND ($2::uuid IS NULL OR cg.study_program_id = $2)`,
    [id, programFilter(scope)],
  );
  if (!result.rows[0]) throw isProgramAdmin(scope) ? await deniedNotFound(scope, 'class_group', id) : notFound();
  return result.rows[0];
}

async function getClassGroup(scope, id) {
  const period = await getActivePeriod(query);
  const row = await fetchGroup(query, scope, id);
  const students = await query(
    `SELECT u.id, u.identifier, s.full_name, s.status, s.cohort_year, s.semester_adjustment
     FROM students s JOIN users u ON u.id = s.user_id
     WHERE s.class_group_id = $1 ORDER BY s.full_name`,
    [id],
  );
  return {
    ...toClassGroup(row, period),
    students: students.rows.map((student) => ({
      id: student.id,
      nim: student.identifier,
      name: student.full_name,
      status: student.status,
      semester: computeSemester(period, { cohortYear: student.cohort_year, semesterAdjustment: student.semester_adjustment }),
    })),
  };
}

/** Dosen wali harus akun dosen yang aktif (null = tanpa dosen wali). */
async function assertAdvisor(client, advisorLecturerId) {
  if (advisorLecturerId === null || advisorLecturerId === undefined) return;
  const result = await client.query(
    "SELECT 1 FROM users u JOIN lecturers l ON l.user_id = u.id WHERE u.id = $1 AND u.is_active",
    [advisorLecturerId],
  );
  if (!result.rows[0]) {
    throw publicError(400, 'VALIDATION_ERROR', 'Data permintaan tidak valid.', [{ field: 'advisorLecturerId', message: 'Dosen wali harus dosen yang aktif.' }]);
  }
}

async function createClassGroup(scope, { studyProgramId: bodyProgramId, cohortYear, section, advisorLecturerId }, ipAddress) {
  const studyProgramId = resolveTargetProgram(scope, bodyProgramId);
  return withTransaction(async (client) => {
    const run = (text, params) => client.query(text, params);
    await assertAdvisor(client, advisorLecturerId);
    const result = await client.query(
      `INSERT INTO class_groups (study_program_id, cohort_year, section, advisor_lecturer_id)
       VALUES ($1, $2, $3, $4) RETURNING id`,
      [studyProgramId, cohortYear, section, advisorLecturerId ?? null],
    ).catch((error) => mapUniqueViolation(error, ...EXISTS));
    const { id } = result.rows[0];
    await adminAudit(client, { adminId: scope.adminId, action: 'ADMIN_CLASS_GROUP_CREATED', entityType: 'class_group', entityId: id, ipAddress, metadata: { cohortYear, section } });
    return toClassGroup(await fetchGroup(run, scope, id), await getActivePeriod(run));
  });
}

async function updateClassGroup(scope, id, body, ipAddress) {
  return withTransaction(async (client) => {
    const run = (text, params) => client.query(text, params);
    await fetchGroup(run, scope, id);
    await client.query('SELECT 1 FROM class_groups WHERE id = $1 FOR UPDATE', [id]);
    if (body.advisorLecturerId !== undefined) await assertAdvisor(client, body.advisorLecturerId);
    await client.query(
      `UPDATE class_groups SET
         section = COALESCE($2, section),
         advisor_lecturer_id = CASE WHEN $3::boolean THEN $4::uuid ELSE advisor_lecturer_id END,
         updated_at = now()
       WHERE id = $1`,
      [id, body.section ?? null, body.advisorLecturerId !== undefined, body.advisorLecturerId ?? null],
    ).catch((error) => mapUniqueViolation(error, ...EXISTS));
    await adminAudit(client, { adminId: scope.adminId, action: 'ADMIN_CLASS_GROUP_UPDATED', entityType: 'class_group', entityId: id, ipAddress, metadata: { fields: Object.keys(body) } });
    return toClassGroup(await fetchGroup(run, scope, id), await getActivePeriod(run));
  });
}

async function deleteClassGroup(scope, id, ipAddress) {
  return withTransaction(async (client) => {
    const run = (text, params) => client.query(text, params);
    const row = await fetchGroup(run, scope, id);
    await client.query('SELECT 1 FROM class_groups WHERE id = $1 FOR UPDATE', [id]);
    const used = await client.query('SELECT 1 FROM students WHERE class_group_id = $1 LIMIT 1', [id]);
    if (used.rows[0]) throw publicError(409, 'CLASS_GROUP_IN_USE', 'Rombel masih berisi mahasiswa sehingga tidak bisa dihapus.');
    await client.query('DELETE FROM class_groups WHERE id = $1', [id]);
    await adminAudit(client, {
      adminId: scope.adminId, action: 'ADMIN_CLASS_GROUP_DELETED', entityType: 'class_group', entityId: id, ipAddress,
      metadata: { cohortYear: row.cohort_year, section: row.section },
    });
    return null;
  });
}

/** Ubah status seluruh mahasiswa rombel sekaligus (mis. wisuda → lulus). */
async function setClassGroupStatus(scope, id, status, ipAddress) {
  return withTransaction(async (client) => {
    await fetchGroup((text, params) => client.query(text, params), scope, id);
    const result = await client.query('UPDATE students SET status = $2 WHERE class_group_id = $1', [id, status]);
    await adminAudit(client, {
      adminId: scope.adminId, action: 'ADMIN_CLASS_GROUP_STATUS_SET', entityType: 'class_group', entityId: id, ipAddress,
      metadata: { status, count: result.rowCount },
    });
    return { status, count: result.rowCount };
  });
}

/**
 * Validasi rombel untuk mahasiswa: harus satu prodi dan satu angkatan. Dipakai saat buat/ubah mahasiswa.
 * Melempar 400 di field classGroupId.
 */
async function assertStudentGroup(client, classGroupId, studyProgramId, cohortYear) {
  if (!classGroupId) return;
  const result = await client.query('SELECT study_program_id, cohort_year FROM class_groups WHERE id = $1 FOR SHARE', [classGroupId]);
  const group = result.rows[0];
  if (!group || group.study_program_id !== studyProgramId || group.cohort_year !== cohortYear) {
    throw publicError(400, 'VALIDATION_ERROR', 'Data permintaan tidak valid.', [{ field: 'classGroupId', message: 'Rombel harus satu prodi dan satu angkatan dengan mahasiswa.' }]);
  }
}

module.exports = {
  listClassGroups, getClassGroup, createClassGroup, updateClassGroup, deleteClassGroup, setClassGroupStatus, assertStudentGroup,
};
