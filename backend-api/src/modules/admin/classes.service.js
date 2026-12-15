/**
 * Kelas = MK kurikulum × rombel × periode (Fase 1B). Dosen pengampu dengan tepat satu koordinator;
 * anggota disalin dari rombel (status aktif) dan bisa ditambah/dikeluarkan per orang.
 */
const { query } = require('../../config/db');
const { publicError } = require('../../middlewares/authenticate');
const { withTransaction, adminAudit, notFound } = require('./helpers');
const { programFilter, isProgramAdmin, deniedNotFound } = require('./scope');
const { computeSemester, classGroupName, getActivePeriod, periodLabel } = require('../../utils/semester');
const { assertLecturersFree } = require('../schedules/conflicts');

const badRequest = (code, message) => publicError(400, code, message);

/** Rombel dalam cakupan admin; di luar cakupan → 404 (+ ACCESS_DENIED untuk admin prodi). */
async function scopedGroup(run, scope, groupId) {
  const result = await run(
    `SELECT cg.id, cg.cohort_year, cg.section, cg.study_program_id, sp.code AS program_code
     FROM class_groups cg JOIN study_programs sp ON sp.id = cg.study_program_id
     WHERE cg.id = $1 AND ($2::uuid IS NULL OR cg.study_program_id = $2)`,
    [groupId, programFilter(scope)],
  );
  if (!result.rows[0]) throw isProgramAdmin(scope) ? await deniedNotFound(scope, 'class_group', groupId) : notFound();
  return result.rows[0];
}

const CLASS_SELECT = `
  SELECT c.id, c.class_group_id, c.academic_period_id,
         co.id AS course_id, co.code AS course_code, co.name AS course_name, co.credits,
         cg.cohort_year, cg.section, cg.study_program_id, sp.code AS program_code,
         ap.start_year, ap.term, ap.is_active AS period_active,
         (SELECT COUNT(*) FROM assignments a WHERE a.class_id = c.id) AS assignment_count
  FROM classes c
  JOIN courses co ON co.id = c.course_id
  JOIN class_groups cg ON cg.id = c.class_group_id
  JOIN study_programs sp ON sp.id = cg.study_program_id
  JOIN academic_periods ap ON ap.id = c.academic_period_id`;

/** Kelas dalam cakupan admin; di luar cakupan → 404 (+ ACCESS_DENIED untuk admin prodi). */
async function scopedClass(run, scope, classId) {
  const result = await run(`${CLASS_SELECT} WHERE c.id = $1 AND ($2::uuid IS NULL OR cg.study_program_id = $2)`, [classId, programFilter(scope)]);
  if (!result.rows[0]) throw isProgramAdmin(scope) ? await deniedNotFound(scope, 'class', classId) : notFound();
  return result.rows[0];
}

async function lecturersOf(run, classIds) {
  const result = await run(
    `SELECT cl.class_id, l.user_id AS id, l.full_name AS name, cl.is_coordinator
     FROM class_lecturers cl JOIN lecturers l ON l.user_id = cl.lecturer_id
     WHERE cl.class_id = ANY($1::uuid[]) ORDER BY cl.is_coordinator DESC, l.full_name`,
    [classIds],
  );
  const byClass = new Map();
  for (const row of result.rows) {
    if (!byClass.has(row.class_id)) byClass.set(row.class_id, []);
    byClass.get(row.class_id).push({ id: row.id, name: row.name, isCoordinator: row.is_coordinator });
  }
  return byClass;
}

const toCourse = (row) => ({ id: row.course_id, code: row.course_code, name: row.course_name, credits: row.credits });

/** Dosen: minimal satu, semua aktif, koordinator salah satunya. */
async function assertLecturers(client, lecturerIds, coordinatorId) {
  if (!lecturerIds.includes(coordinatorId)) throw badRequest('COORDINATOR_REQUIRED', 'Koordinator harus salah satu dosen pengampu.');
  const result = await client.query(
    `SELECT u.id, u.is_active FROM users u JOIN lecturers l ON l.user_id = u.id WHERE u.id = ANY($1::uuid[])`,
    [lecturerIds],
  );
  if (result.rowCount !== new Set(lecturerIds).size) throw badRequest('LECTURER_NOT_FOUND', 'Dosen tidak ditemukan.');
  if (result.rows.some((row) => !row.is_active)) throw badRequest('LECTURER_INACTIVE', 'Dosen nonaktif tidak bisa ditambahkan ke kelas.');
}

async function insertLecturers(client, classId, lecturerIds, coordinatorId) {
  for (const lecturerId of new Set(lecturerIds)) {
    await client.query(
      'INSERT INTO class_lecturers (class_id, lecturer_id, is_coordinator) VALUES ($1, $2, $3)',
      [classId, lecturerId, lecturerId === coordinatorId],
    );
  }
}

/** Kelas rombel di periode aktif + MK yang masih bisa dibuka (semester = semester rombel, prodi rombel atau Umum). */
async function listGroupClasses(scope, groupId) {
  const group = await scopedGroup(query, scope, groupId);
  const period = await getActivePeriod(query);
  if (!period) return { period: null, semester: null, classes: [], offerableCourses: [] };
  const semester = computeSemester(period, { cohortYear: group.cohort_year });
  const classes = await query(
    `${CLASS_SELECT},
       LATERAL (SELECT COUNT(*) AS member_count FROM class_members m WHERE m.class_id = c.id AND m.removed_at IS NULL) mc
     WHERE c.class_group_id = $1 AND c.academic_period_id = $2 ORDER BY co.code`,
    [groupId, period.id],
  );
  const lecturers = await lecturersOf(query, classes.rows.map((row) => row.id));
  const offerable = await query(
    `SELECT co.id, co.code, co.name, co.credits, co.study_program_id IS NULL AS is_general
     FROM courses co
     WHERE co.semester = $1 AND (co.study_program_id = $2 OR co.study_program_id IS NULL)
       AND NOT EXISTS (SELECT 1 FROM classes c WHERE c.course_id = co.id AND c.class_group_id = $3 AND c.academic_period_id = $4)
     ORDER BY co.study_program_id IS NULL, co.code`,
    [semester, group.study_program_id, groupId, period.id],
  );
  return {
    period: { id: period.id, label: periodLabel(period) },
    semester,
    classes: classes.rows.map((row) => ({
      id: row.id,
      course: toCourse(row),
      lecturers: lecturers.get(row.id) ?? [],
      memberCount: Number(row.member_count),
      assignmentCount: Number(row.assignment_count),
    })),
    offerableCourses: offerable.rows.map((row) => ({ id: row.id, code: row.code, name: row.name, credits: row.credits, isGeneral: row.is_general })),
  };
}

/** Buka beberapa kelas sekaligus untuk rombel di periode aktif (satu transaksi). */
async function openGroupClasses(scope, groupId, { courses }, ipAddress) {
  return withTransaction(async (client) => {
    const group = await scopedGroup((sql, params) => client.query(sql, params), scope, groupId);
    const period = await getActivePeriod((sql, params) => client.query(sql, params));
    if (!period) throw badRequest('NO_ACTIVE_PERIOD', 'Belum ada periode akademik aktif.');
    const semester = computeSemester(period, { cohortYear: group.cohort_year });
    for (const item of courses) {
      const course = await client.query(
        'SELECT id FROM courses WHERE id = $1 AND semester = $2 AND (study_program_id = $3 OR study_program_id IS NULL)',
        [item.courseId, semester, group.study_program_id],
      );
      if (!course.rows[0]) throw badRequest('INVALID_COURSE_SELECTION', 'Mata kuliah tidak sesuai prodi atau semester rombel.');
      await assertLecturers(client, item.lecturerIds, item.coordinatorId);
      const created = await client.query(
        'INSERT INTO classes (course_id, class_group_id, academic_period_id) VALUES ($1, $2, $3) RETURNING id',
        [item.courseId, groupId, period.id],
      ).catch(async (error) => {
        if (error.code === '23505') throw publicError(409, 'CLASS_EXISTS', 'Kelas untuk mata kuliah ini sudah dibuka di periode aktif.');
        throw error;
      });
      const classId = created.rows[0].id;
      await insertLecturers(client, classId, item.lecturerIds, item.coordinatorId);
      await client.query(
        `INSERT INTO class_members (class_id, student_id, source)
         SELECT $1, user_id, 'rombel' FROM students WHERE class_group_id = $2 AND status = 'aktif'`,
        [classId, groupId],
      );
      await adminAudit(client, {
        adminId: scope.adminId, action: 'ADMIN_CLASS_CREATED', entityType: 'class', entityId: classId, ipAddress,
        metadata: { courseId: item.courseId, classGroupId: groupId },
      });
    }
    return { created: courses.length };
  });
}

async function getClass(scope, classId) {
  const row = await scopedClass(query, scope, classId);
  const lecturers = await lecturersOf(query, [classId]);
  const members = await query(
    `SELECT u.id, u.identifier, s.full_name, m.source, m.removed_at
     FROM class_members m JOIN students s ON s.user_id = m.student_id JOIN users u ON u.id = m.student_id
     WHERE m.class_id = $1 ORDER BY m.removed_at IS NOT NULL, s.full_name`,
    [classId],
  );
  const period = { startYear: row.start_year, term: row.term };
  const groupSemester = row.period_active ? computeSemester(period, { cohortYear: row.cohort_year }) : null;
  return {
    id: row.id,
    course: toCourse(row),
    classGroup: { id: row.class_group_id, name: classGroupName(row.program_code, groupSemester, row.section, row.cohort_year) },
    period: { id: row.academic_period_id, label: periodLabel(period), isActive: row.period_active },
    lecturers: lecturers.get(classId) ?? [],
    members: members.rows.map((member) => ({
      id: member.id, nim: member.identifier, name: member.full_name, source: member.source, removedAt: member.removed_at,
    })),
    assignmentCount: Number(row.assignment_count),
  };
}

async function setClassLecturers(scope, classId, { lecturerIds, coordinatorId }, ipAddress) {
  await withTransaction(async (client) => {
    await scopedClass((sql, params) => client.query(sql, params), scope, classId);
    await assertLecturers(client, lecturerIds, coordinatorId);
    await assertLecturersFree(client, classId, [...new Set(lecturerIds)]);
    await client.query('DELETE FROM class_lecturers WHERE class_id = $1', [classId]);
    await insertLecturers(client, classId, lecturerIds, coordinatorId);
    await adminAudit(client, {
      adminId: scope.adminId, action: 'ADMIN_CLASS_LECTURERS_UPDATED', entityType: 'class', entityId: classId, ipAddress,
      metadata: { lecturerCount: new Set(lecturerIds).size },
    });
  });
  return getClass(scope, classId);
}

async function addClassMember(scope, classId, { studentId }, ipAddress) {
  await withTransaction(async (client) => {
    const row = await scopedClass((sql, params) => client.query(sql, params), scope, classId);
    const student = await client.query('SELECT study_program_id FROM students WHERE user_id = $1', [studentId]);
    if (!student.rows[0]) throw notFound();
    if (student.rows[0].study_program_id !== row.study_program_id) {
      throw badRequest('STUDENT_OTHER_PROGRAM', 'Hanya mahasiswa dari prodi yang sama yang bisa ditambahkan.');
    }
    const result = await client.query(
      `INSERT INTO class_members (class_id, student_id, source) VALUES ($1, $2, 'manual')
       ON CONFLICT (class_id, student_id) DO UPDATE SET removed_at = NULL, source = 'manual', added_at = now()
         WHERE class_members.removed_at IS NOT NULL
       RETURNING student_id`,
      [classId, studentId],
    );
    if (!result.rows[0]) throw publicError(409, 'MEMBER_EXISTS', 'Mahasiswa sudah menjadi anggota kelas ini.');
    await adminAudit(client, {
      adminId: scope.adminId, action: 'ADMIN_CLASS_MEMBER_ADDED', entityType: 'class', entityId: classId, ipAddress, metadata: { studentId },
    });
  });
  return getClass(scope, classId);
}

async function removeClassMember(scope, classId, studentId, ipAddress) {
  await withTransaction(async (client) => {
    await scopedClass((sql, params) => client.query(sql, params), scope, classId);
    const result = await client.query(
      'UPDATE class_members SET removed_at = now() WHERE class_id = $1 AND student_id = $2 AND removed_at IS NULL',
      [classId, studentId],
    );
    if (!result.rowCount) throw notFound();
    await adminAudit(client, {
      adminId: scope.adminId, action: 'ADMIN_CLASS_MEMBER_REMOVED', entityType: 'class', entityId: classId, ipAddress, metadata: { studentId },
    });
  });
  return getClass(scope, classId);
}

async function deleteClass(scope, classId, ipAddress) {
  await withTransaction(async (client) => {
    const row = await scopedClass((sql, params) => client.query(sql, params), scope, classId);
    if (Number(row.assignment_count) > 0) {
      throw publicError(409, 'CLASS_HAS_ASSIGNMENTS', 'Kelas sudah memiliki tugas dan tidak dapat dihapus.');
    }
    await client.query('DELETE FROM classes WHERE id = $1', [classId]);
    await adminAudit(client, { adminId: scope.adminId, action: 'ADMIN_CLASS_DELETED', entityType: 'class', entityId: classId, ipAddress });
  });
  return { id: classId };
}

/**
 * Masukkan mahasiswa ke semua kelas rombelnya di periode aktif (dipanggil saat dibuat, pindah rombel, atau import).
 * Keanggotaan lama tidak diubah; anggota rombel yang pernah dikeluarkan admin tidak dimasukkan ulang.
 */
async function syncStudentToGroupClasses(client, studentId, classGroupId) {
  if (!classGroupId) return;
  await client.query(
    `INSERT INTO class_members (class_id, student_id, source)
     SELECT c.id, $1, 'rombel' FROM classes c
     JOIN academic_periods ap ON ap.id = c.academic_period_id AND ap.is_active
     JOIN students s ON s.user_id = $1 AND s.status = 'aktif'
     WHERE c.class_group_id = $2
     ON CONFLICT (class_id, student_id) DO NOTHING`,
    [studentId, classGroupId],
  );
}

/** Ringkasan kelas untuk detail mahasiswa/dosen/MK. `where` memakai $1. */
async function classSummaries(where, param) {
  const result = await query(
    `SELECT c.id, co.code, co.name, co.credits, cg.cohort_year, cg.section, sp.code AS program_code,
            ap.start_year, ap.term, ap.is_active,
            (SELECT COUNT(*) FROM class_members m WHERE m.class_id = c.id AND m.removed_at IS NULL) AS member_count
     FROM classes c
     JOIN courses co ON co.id = c.course_id
     JOIN class_groups cg ON cg.id = c.class_group_id
     JOIN study_programs sp ON sp.id = cg.study_program_id
     JOIN academic_periods ap ON ap.id = c.academic_period_id
     WHERE ${where}
     ORDER BY ap.is_active DESC, ap.start_year DESC, ap.term DESC, co.code, cg.section`,
    [param],
  );
  const lecturers = await lecturersOf(query, result.rows.map((row) => row.id));
  return result.rows.map((row) => {
    const period = { startYear: row.start_year, term: row.term };
    return {
      id: row.id,
      course: { code: row.code, name: row.name, credits: row.credits },
      classGroupName: classGroupName(row.program_code, computeSemester(period, { cohortYear: row.cohort_year }), row.section, row.cohort_year),
      period: { label: periodLabel(period), isActive: row.is_active },
      lecturers: (lecturers.get(row.id) ?? []).map(({ name, isCoordinator }) => ({ name, isCoordinator })),
      memberCount: Number(row.member_count),
      _raw: row,
    };
  });
}

const strip = ({ _raw, ...rest }) => rest;

async function classesOfCourse(courseId) {
  return (await classSummaries('c.course_id = $1', courseId)).map(strip);
}

async function classesOfLecturer(lecturerId) {
  const rows = await classSummaries('c.id IN (SELECT class_id FROM class_lecturers WHERE lecturer_id = $1)', lecturerId);
  const coordinator = await query('SELECT class_id FROM class_lecturers WHERE lecturer_id = $1 AND is_coordinator', [lecturerId]);
  const coordinated = new Set(coordinator.rows.map((row) => row.class_id));
  return rows.map((row) => ({ ...strip(row), isCoordinator: coordinated.has(row.id) }));
}

async function classesOfStudent(studentId) {
  const rows = await classSummaries('c.id IN (SELECT class_id FROM class_members WHERE student_id = $1)', studentId);
  const removed = await query('SELECT class_id, removed_at FROM class_members WHERE student_id = $1', [studentId]);
  const removedAt = new Map(removed.rows.map((row) => [row.class_id, row.removed_at]));
  return rows.map((row) => ({ ...strip(row), removedAt: removedAt.get(row.id) ?? null }));
}

module.exports = {
  classesOfCourse, classesOfLecturer, classesOfStudent,
  listGroupClasses, openGroupClasses, getClass, setClassLecturers, addClassMember, removeClassMember, deleteClass,
  syncStudentToGroupClasses, scopedClass,
};
