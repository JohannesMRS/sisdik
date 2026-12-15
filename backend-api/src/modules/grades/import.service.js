/**
 * Import riwayat nilai lama (ekspor SIAKAD) oleh admin (Fase 3). Pratinjau tidak menyimpan; simpan bersifat
 * semua-atau-tidak dan menghasilkan satu batch `import` berstatus `submitted` untuk disahkan Kaprodi.
 * Satu file = satu prodi (diambil dari mahasiswa); admin prodi hanya untuk prodinya.
 */
const { query } = require('../../config/db');
const { publicError } = require('../../middlewares/authenticate');
const { periodLabel } = require('../../utils/semester');
const { withTransaction, adminAudit, notFound } = require('../admin/helpers');
const { programFilter, isProgramAdmin, deniedNotFound } = require('../admin/scope');
const { pointsFor } = require('./scale');
const { parseGradeCsv } = require('./gradeImport');

const invalid = (details) => publicError(400, 'IMPORT_INVALID', 'File import berisi kesalahan. Perbaiki lalu unggah ulang.', details);
const periodKey = (startYear, term) => `${startYear}-${term}`;

async function lookups(rows) {
  const [students, courses, periods] = await Promise.all([
    query(
      `SELECT u.id, u.identifier, st.full_name, st.study_program_id FROM users u JOIN students st ON st.user_id = u.id
       WHERE u.role = 'student' AND u.identifier = ANY($1::text[])`,
      [[...new Set(rows.map((row) => row.nim))]],
    ),
    query('SELECT id, code, study_program_id FROM courses WHERE upper(code) = ANY($1::text[])', [[...new Set(rows.map((row) => row.courseCode))]]),
    query('SELECT id, start_year, term, is_active, starts_on > current_date AS upcoming FROM academic_periods'),
  ]);
  return {
    students: new Map(students.rows.map((row) => [row.identifier, row])),
    courses: new Map(courses.rows.map((row) => [row.code.toUpperCase(), row])),
    periods: new Map(periods.rows.map((row) => [periodKey(row.start_year, row.term), row])),
  };
}

/** Validasi terhadap database; mengembalikan baris siap simpan atau melempar IMPORT_INVALID. */
async function resolveRows(scope, rows) {
  const { students, courses, periods } = await lookups(rows);
  const errors = [];
  const resolved = [];
  let programId = isProgramAdmin(scope) ? scope.studyProgramId : null;

  for (const row of rows) {
    const fail = (field, message) => errors.push({ line: row.line, field, message });
    const student = students.get(row.nim);
    const course = courses.get(row.courseCode);
    const period = periods.get(periodKey(row.startYear, row.term));
    const before = errors.length;
    if (!student) fail('nim', 'NIM mahasiswa tidak ditemukan.');
    else if (programId && student.study_program_id !== programId) {
      fail('nim', isProgramAdmin(scope) ? 'Mahasiswa bukan dari prodi Anda.' : 'Satu file hanya untuk satu prodi.');
    } else programId = student.study_program_id;
    if (!course) fail('kode_mk', `MK ${row.courseCode} belum ada di katalog. Tambahkan MK lebih dulu.`);
    else if (student && course.study_program_id && course.study_program_id !== student.study_program_id) {
      fail('kode_mk', 'MK bukan milik prodi mahasiswa.');
    }
    if (!period) fail('periode', `Periode ${periodLabel(row)} belum dibuat Admin Jurusan.`);
    else if (period.is_active || period.upcoming) fail('periode', 'Import hanya untuk periode yang sudah lewat.');
    if (errors.length === before) resolved.push({ ...row, student, course, period });
  }

  if (resolved.length) {
    const existing = await query(
      `SELECT student_id, course_id, academic_period_id FROM course_grades
       WHERE (student_id, course_id, academic_period_id) IN (SELECT * FROM unnest($1::uuid[], $2::uuid[], $3::uuid[]))`,
      [resolved.map((row) => row.student.id), resolved.map((row) => row.course.id), resolved.map((row) => row.period.id)],
    );
    const taken = new Set(existing.rows.map((row) => `${row.student_id}|${row.course_id}|${row.academic_period_id}`));
    for (const row of resolved) {
      if (taken.has(`${row.student.id}|${row.course.id}|${row.period.id}`)) {
        errors.push({ line: row.line, field: 'baris', message: 'Nilai MK ini pada periode tersebut sudah ada.' });
      }
    }
  }
  if (errors.length) throw invalid(errors.sort((a, b) => a.line - b.line));
  return { rows: resolved, programId };
}

async function importGrades(scope, buffer, { dryRun }, ipAddress) {
  if (!buffer?.length) throw invalid([{ line: 0, field: 'file', message: 'File CSV wajib dipilih.' }]);
  const parsed = parseGradeCsv(buffer.toString('utf8'));
  if (parsed.errors.length) throw invalid(parsed.errors);
  const { rows, programId } = await resolveRows(scope, parsed.rows);

  if (dryRun) {
    return {
      rows: rows.length,
      preview: rows.map((row) => ({
        line: row.line, nim: row.nim, name: row.student.full_name, courseCode: row.course.code,
        period: periodLabel(row), score: row.score, letter: row.letter,
      })),
    };
  }

  return withTransaction(async (client) => {
    const batch = (await client.query(
      `INSERT INTO grade_batches (kind, study_program_id, status, created_by, submitted_by, submitted_at)
       VALUES ('import', $1, 'submitted', $2, $2, now()) RETURNING id`,
      [programId, scope.adminId],
    )).rows[0];
    for (const row of rows) {
      await client.query(
        `INSERT INTO course_grades (batch_id, student_id, course_id, academic_period_id, score, letter, points, source, updated_by)
         VALUES ($1, $2, $3, $4, $5, $6, $7, 'import', $8)`,
        [batch.id, row.student.id, row.course.id, row.period.id, row.score, row.letter, pointsFor(row.letter), scope.adminId],
      ).catch((error) => {
        if (error.code === '23505') throw invalid([{ line: row.line, field: 'baris', message: 'Nilai MK ini pada periode tersebut sudah ada.' }]);
        throw error;
      });
    }
    await adminAudit(client, {
      adminId: scope.adminId, action: 'GRADE_IMPORT_CREATED', entityType: 'grade_batch', entityId: batch.id, ipAddress,
      metadata: { studyProgramId: programId, rows: rows.length },
    });
    return { batchId: batch.id, rows: rows.length };
  });
}

async function listImports(scope) {
  const result = await query(
    `SELECT b.id, b.status, b.created_at, b.review_note, b.reviewed_at, sp.code AS program_code,
            (SELECT count(*)::int FROM course_grades g WHERE g.batch_id = b.id) AS rows
     FROM grade_batches b JOIN study_programs sp ON sp.id = b.study_program_id
     WHERE b.kind = 'import' AND ($1::uuid IS NULL OR b.study_program_id = $1)
     ORDER BY b.created_at DESC`,
    [programFilter(scope)],
  );
  return result.rows.map((row) => ({
    id: row.id, status: row.status, rows: row.rows, studyProgramCode: row.program_code,
    createdAt: row.created_at, reviewedAt: row.reviewed_at, reviewNote: row.review_note,
  }));
}

async function deleteImport(scope, batchId, ipAddress) {
  return withTransaction(async (client) => {
    const found = await client.query("SELECT * FROM grade_batches WHERE id = $1 AND kind = 'import' FOR UPDATE", [batchId]);
    const batch = found.rows[0];
    if (!batch) throw notFound();
    const filter = programFilter(scope);
    if (filter && batch.study_program_id !== filter) throw await deniedNotFound(scope, 'grade_batch', batchId);
    if (batch.status === 'approved') throw publicError(409, 'BATCH_APPROVED', 'Import yang sudah disahkan tidak bisa dihapus.');
    await client.query('DELETE FROM grade_batches WHERE id = $1', [batchId]);
    await adminAudit(client, { adminId: scope.adminId, action: 'GRADE_IMPORT_DELETED', entityType: 'grade_batch', entityId: batchId, ipAddress });
    return null;
  });
}

module.exports = { importGrades, listImports, deleteImport };
