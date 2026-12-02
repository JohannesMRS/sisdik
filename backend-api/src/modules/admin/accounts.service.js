const { query } = require('../../config/db');
const { hashPassword } = require('../../utils/password');
const { publicError } = require('../../middlewares/authenticate');
const { withTransaction, mapUniqueViolation, revokeUserCredentials, adminAudit, notFound } = require('./helpers');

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
  SELECT u.id, u.identifier, u.is_active, u.must_change_password, s.full_name, s.gpa,
         sp.id AS program_id, sp.code AS program_code, sp.name AS program_name
  FROM users u JOIN students s ON s.user_id = u.id
  LEFT JOIN study_programs sp ON sp.id = s.study_program_id`;

function toStudent(row) {
  return {
    id: row.id,
    name: row.full_name,
    nim: row.identifier,
    studyProgram: toProgram(row),
    gpa: Number(row.gpa),
    isActive: row.is_active,
  };
}

/** MK mahasiswa dikelompokkan per semester (dipakai detail mahasiswa dan simpan MK per semester). */
async function getStudentSemesters(run, studentId, onlySemester = null) {
  const result = await run(
    `SELECT c.semester, sc.academic_term, c.id, c.code, c.name, c.credits
     FROM student_courses sc JOIN courses c ON c.id = sc.course_id
     WHERE sc.student_id = $1 AND ($2::smallint IS NULL OR c.semester = $2)
     ORDER BY c.semester, c.code`,
    [studentId, onlySemester],
  );
  const semesters = new Map();
  for (const row of result.rows) {
    if (!semesters.has(row.semester)) {
      semesters.set(row.semester, { semester: row.semester, academicTerm: row.academic_term, courseCount: 0, credits: 0, courses: [] });
    }
    const group = semesters.get(row.semester);
    group.courseCount += 1;
    group.credits += row.credits;
    group.courses.push({ id: row.id, code: row.code, name: row.name, credits: row.credits });
  }
  return [...semesters.values()];
}

async function listStudents(q) {
  const result = await query(
    `${STUDENT_SELECT}
     WHERE u.role = 'student' AND ($1::text IS NULL OR s.full_name ILIKE $1 OR u.identifier ILIKE $1)
     ORDER BY s.full_name LIMIT ${LIST_LIMIT}`,
    [searchPattern(q)],
  );
  return result.rows.map(toStudent);
}

async function getStudent(id) {
  const result = await query(`${STUDENT_SELECT} WHERE u.id = $1 AND u.role = 'student'`, [id]);
  if (!result.rows[0]) throw notFound();
  const row = result.rows[0];
  return { ...toStudent(row), mustChangePassword: row.must_change_password, semesters: await getStudentSemesters(query, id) };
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

async function createStudent(adminId, { fullName, nim, studyProgramId, gpa }, ipAddress) {
  const id = await withTransaction(async (client) => {
    await assertStudyProgramExists(client, studyProgramId);
    const userId = await insertUser(client, nim, 'student');
    await client.query(
      'INSERT INTO students (user_id, full_name, study_program_id, gpa) VALUES ($1, $2, $3, $4)',
      [userId, fullName, studyProgramId, gpa ?? 0],
    );
    await adminAudit(client, { adminId, action: 'ADMIN_USER_CREATED', entityType: 'user', entityId: userId, ipAddress, metadata: { role: 'student' } });
    return userId;
  });
  return getStudent(id);
}

/** Kunci user dengan role itu dan kembalikan data saat ini; 404 bila tidak ada. */
async function lockUser(client, id, role) {
  const profile = role === 'student'
    ? 'p.full_name, p.study_program_id, p.gpa FROM users u JOIN students p ON p.user_id = u.id'
    : 'p.full_name FROM users u JOIN lecturers p ON p.user_id = u.id';
  const result = await client.query(
    `SELECT u.identifier, ${profile} WHERE u.id = $1 AND u.role = $2 FOR UPDATE OF u`,
    [id, role],
  );
  if (!result.rows[0]) throw notFound();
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
    gpa: current.gpa === undefined ? undefined : Number(current.gpa),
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

async function updateStudent(adminId, id, body, ipAddress) {
  await withTransaction(async (client) => {
    const current = await lockUser(client, id, 'student');
    if (body.nim !== undefined) await updateIdentifier(client, id, body.nim);
    if (body.studyProgramId !== undefined) await assertStudyProgramExists(client, body.studyProgramId);
    await client.query(
      `UPDATE students SET full_name = COALESCE($2, full_name), study_program_id = COALESCE($3, study_program_id),
              gpa = COALESCE($4, gpa)
       WHERE user_id = $1`,
      [id, body.fullName ?? null, body.studyProgramId ?? null, body.gpa ?? null],
    );
    await adminAudit(client, {
      adminId, action: 'ADMIN_USER_UPDATED', entityType: 'user', entityId: id, ipAddress, metadata: changedFields(current, body, 'nim'),
    });
  });
  return getStudent(id);
}

const LECTURER_SELECT = `
  SELECT u.id, u.identifier, u.is_active, u.must_change_password, l.full_name,
         (SELECT COUNT(*) FROM lecturer_courses lc WHERE lc.lecturer_id = u.id) AS course_count
  FROM users u JOIN lecturers l ON l.user_id = u.id`;

function toLecturer(row) {
  return { id: row.id, name: row.full_name, nip: row.identifier, isActive: row.is_active, courseCount: Number(row.course_count) };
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
  const courses = await query(
    `SELECT c.id, c.code, c.name, c.semester FROM lecturer_courses lc JOIN courses c ON c.id = lc.course_id
     WHERE lc.lecturer_id = $1 ORDER BY c.semester, c.code`,
    [id],
  );
  return { ...toLecturer(result.rows[0]), mustChangePassword: result.rows[0].must_change_password, courses: courses.rows };
}

async function createLecturer(adminId, { fullName, nip }, ipAddress) {
  const id = await withTransaction(async (client) => {
    const userId = await insertUser(client, nip, 'lecturer');
    await client.query('INSERT INTO lecturers (user_id, full_name) VALUES ($1, $2)', [userId, fullName]);
    await adminAudit(client, { adminId, action: 'ADMIN_USER_CREATED', entityType: 'user', entityId: userId, ipAddress, metadata: { role: 'lecturer' } });
    return userId;
  });
  return getLecturer(id);
}

async function updateLecturer(adminId, id, body, ipAddress) {
  await withTransaction(async (client) => {
    const current = await lockUser(client, id, 'lecturer');
    if (body.nip !== undefined) await updateIdentifier(client, id, body.nip);
    if (body.fullName !== undefined) {
      await client.query('UPDATE lecturers SET full_name = $2 WHERE user_id = $1', [id, body.fullName]);
    }
    await adminAudit(client, {
      adminId, action: 'ADMIN_USER_UPDATED', entityType: 'user', entityId: id, ipAddress, metadata: changedFields(current, body, 'nip'),
    });
  });
  return getLecturer(id);
}

/** Target aksi akun: hanya mahasiswa/dosen; akun admin diperlakukan tidak ada (404). */
async function lockManagedUser(client, id) {
  const result = await client.query(
    "SELECT id, identifier FROM users WHERE id = $1 AND role IN ('student', 'lecturer') FOR UPDATE",
    [id],
  );
  if (!result.rows[0]) throw notFound();
  return result.rows[0];
}

async function setActive(adminId, id, isActive, ipAddress) {
  return withTransaction(async (client) => {
    await lockManagedUser(client, id);
    await client.query('UPDATE users SET is_active = $2, updated_at = now() WHERE id = $1', [id, isActive]);
    // Menonaktifkan mencabut semua akses; mengaktifkan kembali tidak memulihkan biometric/wajah.
    if (!isActive) await revokeUserCredentials(client, id);
    await adminAudit(client, {
      adminId, action: isActive ? 'ADMIN_USER_ACTIVATED' : 'ADMIN_USER_DEACTIVATED', entityType: 'user', entityId: id, ipAddress,
    });
    return { id, isActive };
  });
}

async function resetPassword(adminId, id, ipAddress) {
  return withTransaction(async (client) => {
    const user = await lockManagedUser(client, id);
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
  getStudentSemesters,
  listStudents, getStudent, createStudent, updateStudent,
  listLecturers, getLecturer, createLecturer, updateLecturer,
  setActive, resetPassword,
};
