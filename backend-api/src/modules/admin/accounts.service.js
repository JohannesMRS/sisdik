const { query } = require('../../config/db');
const { summaries, summaryOf } = require('../grades/academic-record');
const { hashPassword } = require('../../utils/password');
const { publicError } = require('../../middlewares/authenticate');
const { withTransaction, mapUniqueViolation, revokeUserCredentials, adminAudit, notFound } = require('./helpers');
const { programFilter, resolveTargetProgram, deniedNotFound, isProgramAdmin, forbidden } = require('./scope');
const { assertStudentGroup } = require('./classGroups.service');
const { syncStudentToGroupClasses, classesOfStudent, classesOfLecturer } = require('./classes.service');
const { activePositionsOf } = require('./positions.service');
const { applyProfileFields } = require('../profile/service');
const { computeSemester, semesterStatus, classGroupName, getActivePeriod } = require('../../utils/semester');

const IDENTIFIER_TAKEN = ['IDENTIFIER_TAKEN', 'NIM/NIP sudah dipakai akun lain.'];
const LIST_LIMIT = 200;

/** Pola ILIKE dari kata kunci; `\`, `%`, dan `_` di-escape agar dicari apa adanya (escape bawaan PostgreSQL = `\`). */
function searchPattern(q) {
  return q ? `%${q.trim().replace(/[\\%_]/g, '\\$&')}%` : null;
}

function toProgram(row) {
  return row.program_id ? { id: row.program_id, code: row.program_code, name: row.program_name } : null;
}

const STUDENT_SELECT = `
  SELECT u.id, u.identifier, u.is_active, u.must_change_password, s.full_name, s.cohort_year,
         s.status, s.semester_adjustment, s.class_group_id, s.gender, s.bio, s.email, s.phone,
         sp.id AS program_id, sp.code AS program_code, sp.name AS program_name, sp.max_semester,
         cg.section AS group_section, cg.cohort_year AS group_cohort
  FROM users u JOIN students s ON s.user_id = u.id
  LEFT JOIN study_programs sp ON sp.id = s.study_program_id
  LEFT JOIN class_groups cg ON cg.id = s.class_group_id`;

function toStudent(row, period) {
  const semester = computeSemester(period, { cohortYear: row.cohort_year, semesterAdjustment: row.semester_adjustment });
  // Nama rombel mengikuti semester rombel (angkatan), bukan penyesuaian cuti pribadi.
  const groupSemester = computeSemester(period, { cohortYear: row.group_cohort });
  return {
    id: row.id,
    name: row.full_name,
    nim: row.identifier,
    studyProgram: toProgram(row),
    gpa: null,
    cohortYear: row.cohort_year,
    classGroup: row.class_group_id
      ? { id: row.class_group_id, name: classGroupName(row.program_code, groupSemester, row.group_section, row.group_cohort) }
      : null,
    status: row.status,
    semesterAdjustment: row.semester_adjustment,
    semester,
    semesterStatus: row.max_semester ? semesterStatus(semester, row.max_semester) : null,
    isActive: row.is_active,
    gender: row.gender,
    bio: row.bio,
    email: row.email,
    phone: row.phone,
  };
}


/** `studyProgramId` menyaring per prodi; admin prodi tetap dikunci ke prodinya. */
async function listStudents(scope, { q, studyProgramId } = {}) {
  const result = await query(
    `${STUDENT_SELECT}
     WHERE u.role = 'student' AND ($1::text IS NULL OR s.full_name ILIKE $1 OR u.identifier ILIKE $1)
       AND ($2::uuid IS NULL OR s.study_program_id = $2)
       AND ($3::uuid IS NULL OR s.study_program_id = $3)
     ORDER BY s.full_name LIMIT ${LIST_LIMIT}`,
    [searchPattern(q), programFilter(scope), studyProgramId ?? null],
  );
  const period = await getActivePeriod(query);
  const academic = await summaries(result.rows.map((row) => row.id));
  return result.rows.map((row) => ({ ...toStudent(row, period), ...academic.get(row.id) }));
}

/** Mahasiswa di luar cakupan admin prodi → 404 + ACCESS_DENIED. */
async function studentNotFound(scope, id) {
  throw isProgramAdmin(scope) ? await deniedNotFound(scope, 'user', id) : notFound();
}

async function getStudent(scope, id) {
  const result = await query(
    `${STUDENT_SELECT} WHERE u.id = $1 AND u.role = 'student' AND ($2::uuid IS NULL OR s.study_program_id = $2)`,
    [id, programFilter(scope)],
  );
  if (!result.rows[0]) await studentNotFound(scope, id);
  const row = result.rows[0];
  return {
    ...toStudent(row, await getActivePeriod(query)), ...(await summaryOf(id)),
    mustChangePassword: row.must_change_password, classes: await classesOfStudent(id),
  };
}

async function assertStudyProgramExists(client, studyProgramId) {
  // FOR SHARE: prodi tidak bisa dihapus bersamaan sebelum transaksi ini selesai.
  const result = await client.query('SELECT 1 FROM study_programs WHERE id = $1 FOR SHARE', [studyProgramId]);
  if (!result.rows[0]) {
    throw publicError(400, 'VALIDATION_ERROR', 'Data permintaan tidak valid.', [{ field: 'studyProgramId', message: 'Program studi tidak ditemukan.' }]);
  }
}

/** Buat baris users dengan password awal = identifier (wajib ganti saat login pertama). */
async function insertUser(client, identifier, role) {
  const passwordHash = await hashPassword(identifier);
  const result = await client.query(
    `INSERT INTO users (identifier, role, password_hash, must_change_password) VALUES ($1, $2, $3, true) RETURNING id`,
    [identifier, role, passwordHash],
  ).catch((error) => mapUniqueViolation(error, ...IDENTIFIER_TAKEN));
  return result.rows[0].id;
}

async function createStudent(scope, { fullName, nim, studyProgramId: bodyProgramId, cohortYear, classGroupId }, ipAddress) {
  const { adminId } = scope;
  const studyProgramId = resolveTargetProgram(scope, bodyProgramId);
  const id = await withTransaction(async (client) => {
    await assertStudyProgramExists(client, studyProgramId);
    await assertStudentGroup(client, classGroupId, studyProgramId, cohortYear);
    const userId = await insertUser(client, nim, 'student');
    await client.query(
      'INSERT INTO students (user_id, full_name, study_program_id, cohort_year, class_group_id) VALUES ($1, $2, $3, $4, $5)',
      [userId, fullName, studyProgramId, cohortYear, classGroupId ?? null],
    );
    await syncStudentToGroupClasses(client, userId, classGroupId);
    await adminAudit(client, { adminId, action: 'ADMIN_USER_CREATED', entityType: 'user', entityId: userId, ipAddress, metadata: { role: 'student' } });
    return userId;
  });
  return getStudent(scope, id);
}

/** Kunci user dengan role itu dan kembalikan data saat ini; 404 bila tidak ada. */
async function lockUser(client, id, role, scope = null) {
  const profile = role === 'student'
    ? `p.full_name, p.study_program_id, p.cohort_year, p.class_group_id, p.status, p.semester_adjustment
       FROM users u JOIN students p ON p.user_id = u.id`
    : 'p.full_name FROM users u JOIN lecturers p ON p.user_id = u.id';
  const programClause = role === 'student' ? ' AND ($3::uuid IS NULL OR p.study_program_id = $3)' : ' AND $3::uuid IS NULL';
  const result = await client.query(
    `SELECT u.identifier, ${profile} WHERE u.id = $1 AND u.role = $2${programClause} FOR UPDATE OF u`,
    [id, role, role === 'student' ? programFilter(scope) : null],
  );
  if (!result.rows[0]) {
    if (role === 'student') await studentNotFound(scope, id);
    throw notFound();
  }
  return result.rows[0];
}

/**
 * Metadata audit edit akun: hanya field yang benar-benar berubah;
 * perubahan NIM/NIP dicatat dari → ke (identifier bukan rahasia).
 */
function changedFields(current, body, identifierKey) {
  const before = {
    fullName: current.full_name,
    [identifierKey]: current.identifier,
    studyProgramId: current.study_program_id,
    cohortYear: current.cohort_year,
    classGroupId: current.class_group_id,
    status: current.status,
    semesterAdjustment: current.semester_adjustment,
  };
  const fields = Object.keys(body).filter((key) => body[key] !== before[key]);
  const metadata = { fields };
  if (fields.includes(identifierKey)) metadata[identifierKey] = { from: before[identifierKey], to: body[identifierKey] };
  return metadata;
}

async function updateIdentifier(client, id, identifier) {
  await client.query('UPDATE users SET identifier = $2, updated_at = now() WHERE id = $1', [id, identifier])
    .catch((error) => mapUniqueViolation(error, ...IDENTIFIER_TAKEN));
}

async function updateStudent(scope, id, body, ipAddress) {
  const { adminId } = scope;
  await withTransaction(async (client) => {
    const current = await lockUser(client, id, 'student', scope);
    if (body.studyProgramId !== undefined) {
      // Admin prodi tidak bisa memindahkan mahasiswa ke prodi lain.
      if (isProgramAdmin(scope) && body.studyProgramId !== scope.studyProgramId) throw notFound();
      await assertStudyProgramExists(client, body.studyProgramId);
    }
    // Rombel (baru atau yang sekarang) harus tetap cocok dengan prodi & angkatan setelah perubahan.
    const classGroupId = body.classGroupId !== undefined ? body.classGroupId : current.class_group_id;
    if (body.classGroupId !== undefined || body.cohortYear !== undefined || body.studyProgramId !== undefined) {
      await assertStudentGroup(client, classGroupId, body.studyProgramId ?? current.study_program_id, body.cohortYear ?? current.cohort_year);
    }
    if (body.nim !== undefined) await updateIdentifier(client, id, body.nim);
    await client.query(
      `UPDATE students SET full_name = COALESCE($2, full_name), study_program_id = COALESCE($3, study_program_id),
              cohort_year = COALESCE($4, cohort_year), class_group_id = $5,
              status = COALESCE($6, status), semester_adjustment = COALESCE($7, semester_adjustment)
       WHERE user_id = $1`,
      [id, body.fullName ?? null, body.studyProgramId ?? null, body.cohortYear ?? null, classGroupId,
        body.status ?? null, body.semesterAdjustment ?? null],
    );
    await applyProfileFields(client, 'students', id, body, ['gender', 'email', 'phone']);
    if (classGroupId !== current.class_group_id) await syncStudentToGroupClasses(client, id, classGroupId);
    await adminAudit(client, {
      adminId, action: 'ADMIN_USER_UPDATED', entityType: 'user', entityId: id, ipAddress, metadata: changedFields(current, body, 'nim'),
    });
  });
  return getStudent(scope, id);
}

const LECTURER_SELECT = `
  SELECT u.id, u.identifier, u.is_active, u.must_change_password, l.full_name,
         l.gender, l.bio, l.email, l.phone, l.academic_title_prefix, l.academic_title_suffix,
         (SELECT COUNT(*) FROM class_lecturers cl JOIN classes c ON c.id = cl.class_id
            JOIN academic_periods ap ON ap.id = c.academic_period_id AND ap.is_active
          WHERE cl.lecturer_id = u.id) AS course_count
  FROM users u JOIN lecturers l ON l.user_id = u.id`;

function toLecturer(row) {
  return {
    id: row.id,
    name: row.full_name,
    nip: row.identifier,
    isActive: row.is_active,
    courseCount: Number(row.course_count),
    gender: row.gender,
    bio: row.bio,
    email: row.email,
    phone: row.phone,
    academicTitlePrefix: row.academic_title_prefix,
    academicTitleSuffix: row.academic_title_suffix,
  };
}

async function listLecturers(q) {
  const result = await query(
    `${LECTURER_SELECT}
     WHERE u.role = 'lecturer' AND ($1::text IS NULL OR l.full_name ILIKE $1 OR u.identifier ILIKE $1)
     ORDER BY l.full_name LIMIT ${LIST_LIMIT}`,
    [searchPattern(q)],
  );
  return result.rows.map(toLecturer);
}

async function getLecturer(id) {
  const result = await query(`${LECTURER_SELECT} WHERE u.id = $1 AND u.role = 'lecturer'`, [id]);
  if (!result.rows[0]) throw notFound();
  return {
    ...toLecturer(result.rows[0]),
    mustChangePassword: result.rows[0].must_change_password,
    classes: await classesOfLecturer(id),
    positions: await activePositionsOf(id),
  };
}

async function createLecturer({ adminId, departmentId }, { fullName, nip }, ipAddress) {
  const id = await withTransaction(async (client) => {
    const userId = await insertUser(client, nip, 'lecturer');
    await client.query('INSERT INTO lecturers (user_id, full_name, department_id) VALUES ($1, $2, $3)', [userId, fullName, departmentId]);
    await adminAudit(client, { adminId, action: 'ADMIN_USER_CREATED', entityType: 'user', entityId: userId, ipAddress, metadata: { role: 'lecturer' } });
    return userId;
  });
  return getLecturer(id);
}

async function updateLecturer({ adminId }, id, body, ipAddress) {
  await withTransaction(async (client) => {
    const current = await lockUser(client, id, 'lecturer');
    if (body.nip !== undefined) await updateIdentifier(client, id, body.nip);
    if (body.fullName !== undefined) {
      await client.query('UPDATE lecturers SET full_name = $2 WHERE user_id = $1', [id, body.fullName]);
    }
    await applyProfileFields(client, 'lecturers', id, body, ['gender', 'email', 'phone', 'academicTitlePrefix', 'academicTitleSuffix']);
    await adminAudit(client, {
      adminId, action: 'ADMIN_USER_UPDATED', entityType: 'user', entityId: id, ipAddress, metadata: changedFields(current, body, 'nip'),
    });
  });
  return getLecturer(id);
}

/** Target aksi akun: hanya mahasiswa/dosen; akun admin diperlakukan tidak ada (404). */
async function lockManagedUser(client, id, scope) {
  const result = await client.query(
    `SELECT u.id, u.identifier, u.role, s.study_program_id FROM users u LEFT JOIN students s ON s.user_id = u.id
     WHERE u.id = $1 AND u.role IN ('student', 'lecturer') FOR UPDATE OF u`,
    [id],
  );
  const user = result.rows[0];
  if (!user) throw notFound();
  if (isProgramAdmin(scope)) {
    // Admin prodi hanya mengelola mahasiswa prodinya; akun dosen milik jurusan.
    if (user.role === 'lecturer') throw forbidden();
    if (user.study_program_id !== scope.studyProgramId) throw await deniedNotFound(scope, 'user', id);
  }
  return user;
}

async function setActive(scope, id, isActive, ipAddress) {
  const { adminId } = scope;
  return withTransaction(async (client) => {
    await lockManagedUser(client, id, scope);
    await client.query('UPDATE users SET is_active = $2, updated_at = now() WHERE id = $1', [id, isActive]);
    // Menonaktifkan mencabut semua akses; mengaktifkan kembali tidak memulihkan biometric/wajah.
    if (!isActive) await revokeUserCredentials(client, id);
    await adminAudit(client, {
      adminId, action: isActive ? 'ADMIN_USER_ACTIVATED' : 'ADMIN_USER_DEACTIVATED', entityType: 'user', entityId: id, ipAddress,
    });
    return { id, isActive };
  });
}

async function resetPassword(scope, id, ipAddress) {
  const { adminId } = scope;
  return withTransaction(async (client) => {
    const user = await lockManagedUser(client, id, scope);
    const passwordHash = await hashPassword(user.identifier);
    await client.query(
      'UPDATE users SET password_hash = $2, must_change_password = true, updated_at = now() WHERE id = $1',
      [id, passwordHash],
    );
    await revokeUserCredentials(client, id);
    await client.query("INSERT INTO password_histories (user_id, change_type) VALUES ($1, 'admin_reset')", [id]);
    await client.query(
      "UPDATE password_reset_requests SET status = 'done', handled_at = now() WHERE user_id = $1 AND status = 'pending'",
      [id],
    );
    await adminAudit(client, { adminId, action: 'ADMIN_PASSWORD_RESET', entityType: 'user', entityId: id, ipAddress });
    return null;
  });
}

module.exports = {
  listStudents, getStudent, createStudent, updateStudent,
  listLecturers, getLecturer, createLecturer, updateLecturer,
  setActive, resetPassword,
};
