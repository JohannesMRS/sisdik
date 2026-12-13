const { query } = require('../../config/db');
const { publicError } = require('../../middlewares/authenticate');
const { withTransaction, adminAudit, notFound } = require('./helpers');
const { getStudentSemesters } = require('./accounts.service');
const { programFilter, isProgramAdmin, deniedNotFound } = require('./scope');

async function findStudent(run, scope, studentId, lock = false) {
  const result = await run(
    `SELECT s.user_id, s.study_program_id FROM students s JOIN users u ON u.id = s.user_id
     WHERE s.user_id = $1 AND u.role = 'student' AND ($2::uuid IS NULL OR s.study_program_id = $2)${lock ? ' FOR UPDATE OF s' : ''}`,
    [studentId, programFilter(scope)],
  );
  if (!result.rows[0]) throw isProgramAdmin(scope) ? await deniedNotFound(scope, 'user', studentId) : notFound();
  return result.rows[0];
}

/**
 * Kandidat MK semester N: MK prodi mahasiswa + MK Umum + MK yang sedang diambil walau prodinya lain.
 * `locked` = mahasiswa sudah punya pengumpulan pada tugas MK itu (tidak boleh dilepas).
 */
async function getCourseOptions(scope, studentId, semester) {
  const student = await findStudent(query, scope, studentId);
  const result = await query(
    `SELECT c.id, c.code, c.name, c.credits, c.study_program_id,
            sc.academic_term, sc.course_id IS NOT NULL AS taken,
            EXISTS (
              SELECT 1 FROM assignment_submissions sub JOIN assignments a ON a.id = sub.assignment_id
              WHERE a.course_id = c.id AND sub.student_id = $1
            ) AS locked
     FROM courses c
     LEFT JOIN student_courses sc ON sc.course_id = c.id AND sc.student_id = $1
     WHERE c.semester = $2
       AND (c.study_program_id IS NULL OR c.study_program_id = $3 OR sc.course_id IS NOT NULL)
     ORDER BY (c.study_program_id IS NULL), c.code`,
    [studentId, semester, student.study_program_id],
  );
  const configured = result.rows.some((row) => row.taken);
  return {
    semester,
    academicTerm: result.rows.find((row) => row.taken)?.academic_term ?? null,
    configured,
    options: result.rows.map((row) => ({
      id: row.id,
      code: row.code,
      name: row.name,
      credits: row.credits,
      isGeneral: row.study_program_id === null,
      otherProgram: row.study_program_id !== null && row.study_program_id !== student.study_program_id,
      // Semester yang belum pernah diatur: semua kandidat tercentang otomatis.
      selected: configured ? row.taken : true,
      locked: row.locked,
    })),
  };
}

async function setSemesterCourses(scope, studentId, semester, { academicTerm, courseIds }, ipAddress) {
  const { adminId } = scope;
  return withTransaction(async (client) => {
    const run = (text, params) => client.query(text, params);
    const student = await findStudent(run, scope, studentId, true);
    if (!student.study_program_id) {
      throw publicError(400, 'STUDENT_NO_PROGRAM', 'Isi program studi mahasiswa terlebih dahulu.');
    }

    const current = await client.query(
      `SELECT c.id, c.code FROM student_courses sc JOIN courses c ON c.id = sc.course_id
       WHERE sc.student_id = $1 AND c.semester = $2`,
      [studentId, semester],
    );
    const currentIds = new Set(current.rows.map((row) => row.id));

    // Setiap MK harus di semester ini dan milik prodi mahasiswa, Umum, atau sudah diambil sebelumnya.
    const chosen = await client.query(
      // FOR SHARE: semester/prodi MK tidak bisa diubah bersamaan sebelum transaksi ini selesai.
      'SELECT id, code, semester, study_program_id FROM courses WHERE id = ANY($1::uuid[]) FOR SHARE',
      [courseIds],
    );
    const valid = chosen.rows.filter((row) => row.semester === semester && (
      row.study_program_id === null || row.study_program_id === student.study_program_id || currentIds.has(row.id)
    ));
    if (valid.length !== courseIds.length) {
      throw publicError(400, 'INVALID_COURSE_SELECTION', 'Ada mata kuliah yang bukan untuk semester atau prodi mahasiswa ini.');
    }

    const chosenIds = new Set(courseIds);
    const removed = current.rows.filter((row) => !chosenIds.has(row.id));
    if (removed.length > 0) {
      const withSubmissions = await client.query(
        `SELECT DISTINCT c.code FROM assignment_submissions sub
         JOIN assignments a ON a.id = sub.assignment_id JOIN courses c ON c.id = a.course_id
         WHERE sub.student_id = $1 AND a.course_id = ANY($2::uuid[]) ORDER BY c.code`,
        [studentId, removed.map((row) => row.id)],
      );
      if (withSubmissions.rows[0]) {
        const codes = withSubmissions.rows.map((row) => row.code).join(', ');
        throw publicError(409, 'COURSE_HAS_SUBMISSIONS', `${codes} tidak bisa dilepas: mahasiswa sudah mengumpulkan tugas.`);
      }
      await client.query(
        'DELETE FROM student_courses WHERE student_id = $1 AND course_id = ANY($2::uuid[])',
        [studentId, removed.map((row) => row.id)],
      );
    }
    if (courseIds.length > 0) {
      await client.query(
        `INSERT INTO student_courses (student_id, course_id, academic_term)
         SELECT $1, unnest($2::uuid[]), $3
         ON CONFLICT (student_id, course_id) DO UPDATE SET academic_term = EXCLUDED.academic_term`,
        [studentId, courseIds, academicTerm],
      );
    }

    const codeOf = new Map(chosen.rows.map((row) => [row.id, row.code]));
    await adminAudit(client, {
      adminId, action: 'ADMIN_STUDENT_COURSES_SET', entityType: 'user', entityId: studentId, ipAddress,
      metadata: {
        semester,
        academicTerm,
        added: courseIds.filter((courseId) => !currentIds.has(courseId)).map((courseId) => codeOf.get(courseId)).sort(),
        removed: removed.map((row) => row.code).sort(),
      },
    });

    const [group] = await getStudentSemesters(run, studentId, semester);
    return group ?? { semester, academicTerm, courseCount: 0, credits: 0, courses: [] };
  });
}

module.exports = { getCourseOptions, setSemesterCourses };
