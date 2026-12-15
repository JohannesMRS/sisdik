/**
 * Pengesahan nilai oleh Kaprodi (Fase 3). Kaprodi = jabatan `kaprodi` aktif (sudah mulai, belum diakhiri)
 * untuk prodi pemilik batch. Batch dan revisi prodi lain → 404 + ACCESS_DENIED.
 */
const { query } = require('../../config/db');
const { publicError } = require('../../middlewares/authenticate');
const { writeAudit } = require('../../utils/audit');
const { withTransaction } = require('../attendance/service');
const { periodLabel, computeSemester, classGroupName } = require('../../utils/semester');
const { letterFor } = require('./scale');

const num = (value) => (value === null || value === undefined ? null : Number(value));

/** Prodi tempat dosen menjabat Kaprodi hari ini (konsisten dengan `activePositionsOf`: ends_on NULL). */
async function kaprodiPrograms(lecturerId) {
  const result = await query(
    `SELECT study_program_id FROM lecturer_positions
     WHERE lecturer_id = $1 AND position = 'kaprodi' AND ends_on IS NULL AND starts_on <= current_date`,
    [lecturerId],
  );
  return result.rows.map((row) => row.study_program_id);
}

async function requireKaprodi(lecturerId) {
  const programs = await kaprodiPrograms(lecturerId);
  if (!programs.length) throw publicError(403, 'NOT_KAPRODI', 'Menu ini hanya untuk Kaprodi yang sedang menjabat.');
  return programs;
}

async function denied(userId, ipAddress, entityType, entityId) {
  await writeAudit({ userId, action: 'ACCESS_DENIED', entityType, entityId, ipAddress });
  return publicError(404, 'NOT_FOUND', 'Data tidak ditemukan.');
}

const BATCH_SELECT = `
  SELECT b.*, sp.code AS program_code, sp.name AS program_name,
         ap.start_year, ap.term,
         k.id AS klass_id, c.code AS course_code, c.name AS course_name,
         csp.code AS group_program_code, cg.cohort_year, cg.section,
         COALESCE(lu.full_name, au.full_name) AS submitted_by_name,
         (SELECT count(*)::int FROM course_grades g WHERE g.batch_id = b.id) AS student_count
  FROM grade_batches b
  JOIN study_programs sp ON sp.id = b.study_program_id
  LEFT JOIN academic_periods ap ON ap.id = b.academic_period_id
  LEFT JOIN classes k ON k.id = b.class_id
  LEFT JOIN courses c ON c.id = k.course_id
  LEFT JOIN class_groups cg ON cg.id = k.class_group_id
  LEFT JOIN study_programs csp ON csp.id = cg.study_program_id
  LEFT JOIN lecturers lu ON lu.user_id = b.submitted_by
  LEFT JOIN admins au ON au.user_id = b.submitted_by`;

const toBatch = (row) => ({
  id: row.id,
  kind: row.kind,
  status: row.status,
  class: row.klass_id ? {
    id: row.klass_id,
    courseCode: row.course_code,
    courseName: row.course_name,
    classGroupName: classGroupName(
      row.group_program_code, computeSemester({ startYear: row.start_year, term: row.term }, { cohortYear: row.cohort_year }), row.section, row.cohort_year,
    ),
  } : null,
  studyProgram: { code: row.program_code, name: row.program_name },
  period: row.start_year ? { label: periodLabel({ startYear: row.start_year, term: row.term }) } : null,
  submittedAt: row.submitted_at,
  submittedBy: row.submitted_by_name,
  reviewNote: row.review_note,
  studentCount: row.student_count,
});

async function listApprovals(lecturerId) {
  const programs = await requireKaprodi(lecturerId);
  const batches = await query(
    `${BATCH_SELECT} WHERE b.status = 'submitted' AND b.study_program_id = ANY($1::uuid[]) ORDER BY b.submitted_at`,
    [programs],
  );
  const revisions = await query(
    `SELECT r.*, g.student_id, st.full_name AS student_name, u.identifier AS nim, c.code AS course_code, c.name AS course_name,
            l.full_name AS requested_by_name
     FROM grade_revisions r
     JOIN course_grades g ON g.id = r.course_grade_id
     JOIN grade_batches b ON b.id = g.batch_id
     JOIN students st ON st.user_id = g.student_id
     JOIN users u ON u.id = g.student_id
     JOIN courses c ON c.id = g.course_id
     LEFT JOIN lecturers l ON l.user_id = r.requested_by
     WHERE r.status = 'pending' AND b.study_program_id = ANY($1::uuid[])
     ORDER BY r.requested_at`,
    [programs],
  );
  return {
    batches: batches.rows.map(toBatch),
    revisions: revisions.rows.map((row) => ({
      id: row.id,
      student: { id: row.student_id, name: row.student_name, nim: row.nim },
      course: { code: row.course_code, name: row.course_name },
      oldScore: num(row.old_score),
      oldLetter: row.old_letter.trim(),
      newScore: num(row.new_score),
      newLetter: row.new_letter.trim(),
      reason: row.reason,
      requestedBy: row.requested_by_name,
      requestedAt: row.requested_at,
    })),
  };
}

/** Batch milik prodi Kaprodi; lainnya 404 + audit. */
async function ownedBatch(lecturerId, batchId, ipAddress, client = { query }, lock = false) {
  const programs = await requireKaprodi(lecturerId);
  const result = await client.query(
    `SELECT * FROM grade_batches WHERE id = $1 AND study_program_id = ANY($2::uuid[])${lock ? ' FOR UPDATE' : ''}`,
    [batchId, programs],
  );
  if (!result.rows[0]) throw await denied(lecturerId, ipAddress, 'grade_batch', batchId);
  return result.rows[0];
}

async function getBatch(lecturerId, batchId, ipAddress) {
  await ownedBatch(lecturerId, batchId, ipAddress);
  const batch = (await query(`${BATCH_SELECT} WHERE b.id = $1`, [batchId])).rows[0];
  const grades = await query(
    `SELECT g.student_id, st.full_name, u.identifier, c.code AS course_code, c.name AS course_name, g.score, g.letter
     FROM course_grades g
     JOIN students st ON st.user_id = g.student_id JOIN users u ON u.id = g.student_id JOIN courses c ON c.id = g.course_id
     WHERE g.batch_id = $1 ORDER BY st.full_name, c.code`,
    [batchId],
  );
  return {
    ...toBatch(batch),
    grades: grades.rows.map((row) => ({
      studentId: row.student_id,
      name: row.full_name,
      nim: row.identifier,
      courseCode: row.course_code,
      courseName: row.course_name,
      score: num(row.score),
      letter: row.letter.trim(),
    })),
  };
}

async function reviewBatch(lecturerId, batchId, decision, note, ipAddress) {
  const trimmed = note?.trim() || null;
  if (decision === 'returned' && !trimmed) throw publicError(400, 'NOTE_REQUIRED', 'Catatan wajib diisi saat mengembalikan nilai.');
  const row = await withTransaction(async (client) => {
    const batch = await ownedBatch(lecturerId, batchId, ipAddress, client, true);
    if (batch.status !== 'submitted') throw publicError(409, 'BATCH_NOT_SUBMITTED', 'Nilai ini tidak sedang menunggu pengesahan.');
    return (await client.query(
      `UPDATE grade_batches SET status = $2, reviewed_by = $3, reviewed_at = now(), review_note = $4
       WHERE id = $1 RETURNING *`,
      [batchId, decision, lecturerId, trimmed],
    )).rows[0];
  });
  await writeAudit({
    userId: lecturerId,
    action: decision === 'approved' ? 'GRADE_BATCH_APPROVED' : 'GRADE_BATCH_RETURNED',
    entityType: 'grade_batch', entityId: batchId, ipAddress,
    metadata: decision === 'approved' ? { kind: row.kind } : { note: trimmed },
  });
  return { id: row.id, status: row.status, reviewNote: row.review_note, reviewedAt: row.reviewed_at };
}

async function decideRevision(lecturerId, revisionId, decision, note, ipAddress) {
  const programs = await requireKaprodi(lecturerId);
  const result = await withTransaction(async (client) => {
    const found = await client.query(
      `SELECT r.*, g.score AS current_score, g.student_id FROM grade_revisions r
       JOIN course_grades g ON g.id = r.course_grade_id
       JOIN grade_batches b ON b.id = g.batch_id AND b.study_program_id = ANY($2::uuid[])
       WHERE r.id = $1 FOR UPDATE OF r`,
      [revisionId, programs],
    );
    const revision = found.rows[0];
    if (!revision) throw await denied(lecturerId, ipAddress, 'grade_revision', revisionId);
    if (revision.status !== 'pending') throw publicError(409, 'REVISION_DECIDED', 'Revisi ini sudah diputuskan.');
    if (decision === 'approved') {
      const { letter, points } = letterFor(revision.new_score);
      await client.query(
        'UPDATE course_grades SET score = $2, letter = $3, points = $4, updated_by = $5, updated_at = now() WHERE id = $1',
        [revision.course_grade_id, revision.new_score, letter, points, lecturerId],
      );
    }
    const updated = (await client.query(
      `UPDATE grade_revisions SET status = $2, decided_by = $3, decided_at = now(), decision_note = $4
       WHERE id = $1 RETURNING *`,
      [revisionId, decision, lecturerId, note?.trim() || null],
    )).rows[0];
    return { revision, updated };
  });
  await writeAudit({
    userId: lecturerId,
    action: decision === 'approved' ? 'GRADE_REVISED' : 'GRADE_REVISION_REJECTED',
    entityType: 'grade_revision', entityId: revisionId, ipAddress,
    metadata: { studentId: result.revision.student_id, from: num(result.revision.current_score), to: num(result.revision.new_score) },
  });
  return { id: result.updated.id, status: result.updated.status, decisionNote: result.updated.decision_note };
}

/** Jabatan aktif dosen untuk profil: [{position, studyProgramCode}]. */
async function activePositions(lecturerId) {
  const result = await query(
    `SELECT lp.position, sp.code AS program_code FROM lecturer_positions lp
     LEFT JOIN study_programs sp ON sp.id = lp.study_program_id
     WHERE lp.lecturer_id = $1 AND lp.ends_on IS NULL AND lp.starts_on <= current_date
     ORDER BY lp.position, sp.code`,
    [lecturerId],
  );
  return result.rows.map((row) => ({ position: row.position, studyProgramCode: row.program_code }));
}

module.exports = { listApprovals, getBatch, reviewBatch, decideRevision, activePositions };
