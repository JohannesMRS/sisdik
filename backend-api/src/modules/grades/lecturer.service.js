/**
 * Nilai akhir kelas oleh dosen (Fase 3): draft oleh semua pengampu, kunci & ajukan oleh koordinator,
 * revisi setelah disahkan. Status disimpan per batch kelas; perubahan status mengunci batch (FOR UPDATE).
 */
const { query } = require('../../config/db');
const { publicError } = require('../../middlewares/authenticate');
const { writeAudit } = require('../../utils/audit');
const { withTransaction, closedSessionsOf, recordsFor, summarize } = require('../attendance/service');
const { letterFor } = require('./scale');

const EDITABLE = ['draft', 'returned'];
const num = (value) => (value === null || value === undefined ? null : Number(value));

async function denied(userId, ipAddress, entityType, entityId) {
  await writeAudit({ userId, action: 'ACCESS_DENIED', entityType, entityId, ipAddress });
  return publicError(404, 'NOT_FOUND', 'Kelas tidak ditemukan.');
}

/** Kelas yang diampu dosen beserta MK, periode, prodi rombel, dan peran koordinator. */
async function lecturerClass(lecturerId, classId, ipAddress) {
  const result = await query(
    `SELECT k.id, k.course_id, k.academic_period_id, cl.is_coordinator, cg.study_program_id,
            -- Boleh dinilai: periode aktif atau periode yang sudah dimulai; periode mendatang ditolak.
            (NOT ap.is_active AND ap.starts_on > current_date) AS not_started
     FROM classes k
     JOIN class_lecturers cl ON cl.class_id = k.id AND cl.lecturer_id = $1
     JOIN class_groups cg ON cg.id = k.class_group_id
     JOIN academic_periods ap ON ap.id = k.academic_period_id
     WHERE k.id = $2`,
    [lecturerId, classId],
  );
  if (!result.rows[0]) throw await denied(lecturerId, ipAddress, 'class', classId);
  return result.rows[0];
}

async function batchOf(classId, client = { query }) {
  return (await client.query('SELECT * FROM grade_batches WHERE class_id = $1', [classId])).rows[0] || null;
}

/** Batch kelas terkunci untuk transaksi ini; dibuat sebagai draft bila belum ada. */
async function lockBatch(client, klass, lecturerId) {
  await client.query(
    `INSERT INTO grade_batches (kind, class_id, study_program_id, academic_period_id, created_by)
     VALUES ('class', $1, $2, $3, $4) ON CONFLICT (class_id) WHERE class_id IS NOT NULL DO NOTHING`,
    [klass.id, klass.study_program_id, klass.academic_period_id, lecturerId],
  );
  return (await client.query('SELECT * FROM grade_batches WHERE class_id = $1 FOR UPDATE', [klass.id])).rows[0];
}

const locked = () => publicError(409, 'BATCH_LOCKED', 'Nilai kelas ini sudah diajukan atau disahkan dan tidak bisa diubah.');

const toBatch = (row) => (row ? {
  id: row.id,
  status: row.status,
  reviewNote: row.review_note,
  submittedAt: row.submitted_at,
  reviewedAt: row.reviewed_at,
} : null);

async function getFinalGrades(lecturerId, classId, ipAddress) {
  const klass = await lecturerClass(lecturerId, classId, ipAddress);
  const batch = await batchOf(classId);
  const members = (await query(
    `SELECT cm.student_id, cm.removed_at, st.full_name, u.identifier
     FROM class_members cm JOIN students st ON st.user_id = cm.student_id JOIN users u ON u.id = cm.student_id
     WHERE cm.class_id = $1 ORDER BY st.full_name`,
    [classId],
  )).rows;
  const grades = new Map(batch ? (await query(
    `SELECT g.student_id, g.score, g.letter,
            (SELECT row_to_json(r) FROM (
               SELECT id, status, new_score, new_letter, reason FROM grade_revisions
               WHERE course_grade_id = g.id ORDER BY requested_at DESC LIMIT 1) r) AS revision
     FROM course_grades g WHERE g.batch_id = $1`,
    [batch.id],
  )).rows.map((row) => [row.student_id, row]) : []);
  const averages = new Map((await query(
    `SELECT ag.student_id, ROUND(AVG(ag.score), 1) AS average
     FROM assignment_grades ag JOIN assignments a ON a.id = ag.assignment_id
     WHERE a.class_id = $1 GROUP BY ag.student_id`,
    [classId],
  )).rows.map((row) => [row.student_id, Number(row.average)]));
  const sessions = await closedSessionsOf(classId);
  const records = await recordsFor(sessions.map((row) => row.id));

  return {
    batch: toBatch(batch),
    isCoordinator: klass.is_coordinator,
    students: members.map((member) => {
      const grade = grades.get(member.student_id);
      const revision = grade?.revision;
      return {
        studentId: member.student_id,
        name: member.full_name,
        nim: member.identifier,
        removed: member.removed_at !== null,
        score: num(grade?.score),
        letter: grade ? grade.letter.trim() : null,
        assignmentAverage: averages.get(member.student_id) ?? null,
        attendancePercent: sessions.length ? summarize(sessions, records, member.student_id).percent : null,
        revision: revision ? { id: revision.id, status: revision.status, newScore: num(revision.new_score), reason: revision.reason } : null,
      };
    }),
  };
}

async function saveFinalGrade(lecturerId, classId, studentId, score, ipAddress) {
  const klass = await lecturerClass(lecturerId, classId, ipAddress);
  if (klass.not_started) throw publicError(400, 'PERIOD_NOT_STARTED', 'Periode kelas ini belum dimulai.');
  const member = await query('SELECT 1 FROM class_members WHERE class_id = $1 AND student_id = $2', [classId, studentId]);
  if (!member.rowCount) throw await denied(lecturerId, ipAddress, 'user', studentId);
  const { letter, points } = letterFor(score);

  const previous = await withTransaction(async (client) => {
    const batch = await lockBatch(client, klass, lecturerId);
    if (!EDITABLE.includes(batch.status)) throw locked();
    const before = await client.query(
      'SELECT score FROM course_grades WHERE batch_id = $1 AND student_id = $2', [batch.id, studentId],
    );
    const saved = await client.query(
      `INSERT INTO course_grades (batch_id, student_id, course_id, academic_period_id, score, letter, points, source, updated_by)
       VALUES ($1, $2, $3, $4, $5, $6, $7, 'class', $8)
       ON CONFLICT (student_id, course_id, academic_period_id) DO UPDATE
         SET score = EXCLUDED.score, letter = EXCLUDED.letter, points = EXCLUDED.points,
             updated_by = EXCLUDED.updated_by, updated_at = now()
         WHERE course_grades.batch_id = EXCLUDED.batch_id
       RETURNING id`,
      [batch.id, studentId, klass.course_id, klass.academic_period_id, score, letter, points, lecturerId],
    );
    // Nilai MK & periode yang sama sudah ada dari batch lain (mis. impor): jangan ditimpa.
    if (!saved.rowCount) throw publicError(409, 'GRADE_EXISTS', 'Mahasiswa ini sudah punya nilai MK yang sama pada periode ini.');
    return num(before.rows[0]?.score);
  });

  await writeAudit({
    userId: lecturerId, action: 'FINAL_GRADE_SAVED', entityType: 'class', entityId: classId, ipAddress,
    metadata: { studentId, from: previous, to: score },
  });
  return { studentId, score, letter };
}

async function submitFinalGrades(lecturerId, classId, ipAddress) {
  const klass = await lecturerClass(lecturerId, classId, ipAddress);
  if (!klass.is_coordinator) throw publicError(403, 'COORDINATOR_ONLY', 'Hanya dosen koordinator yang dapat mengunci dan mengajukan nilai.');
  if (klass.not_started) throw publicError(400, 'PERIOD_NOT_STARTED', 'Periode kelas ini belum dimulai.');

  const batch = await withTransaction(async (client) => {
    const current = await lockBatch(client, klass, lecturerId);
    if (!EDITABLE.includes(current.status)) throw locked();
    const missing = await client.query(
      `SELECT count(*)::int AS n FROM class_members cm
       WHERE cm.class_id = $1 AND cm.removed_at IS NULL
         AND NOT EXISTS (SELECT 1 FROM course_grades g WHERE g.batch_id = $2 AND g.student_id = cm.student_id)`,
      [classId, current.id],
    );
    if (missing.rows[0].n > 0) {
      throw publicError(400, 'GRADES_INCOMPLETE', `${missing.rows[0].n} mahasiswa belum diberi nilai.`);
    }
    return (await client.query(
      `UPDATE grade_batches SET status = 'submitted', submitted_by = $2, submitted_at = now()
       WHERE id = $1 RETURNING *`,
      [current.id, lecturerId],
    )).rows[0];
  });

  await writeAudit({
    userId: lecturerId, action: 'GRADE_BATCH_SUBMITTED', entityType: 'grade_batch', entityId: batch.id, ipAddress, metadata: { classId },
  });
  return toBatch(batch);
}

async function requestRevision(lecturerId, classId, studentId, { score, reason }, ipAddress) {
  await lecturerClass(lecturerId, classId, ipAddress);
  const found = await query(
    `SELECT g.id, g.score, g.letter, b.status FROM course_grades g
     JOIN grade_batches b ON b.id = g.batch_id AND b.class_id = $1
     WHERE g.student_id = $2`,
    [classId, studentId],
  );
  const grade = found.rows[0];
  if (!grade || grade.status !== 'approved') {
    throw publicError(409, 'GRADE_NOT_APPROVED', 'Revisi hanya untuk nilai yang sudah disahkan.');
  }
  const pending = await query("SELECT 1 FROM grade_revisions WHERE course_grade_id = $1 AND status = 'pending'", [grade.id]);
  const pendingError = () => publicError(409, 'REVISION_PENDING', 'Masih ada revisi yang menunggu keputusan Kaprodi.');
  if (pending.rowCount) throw pendingError();

  const { letter } = letterFor(score);
  const row = await withTransaction(async (client) => {
    try {
      return (await client.query(
        `INSERT INTO grade_revisions (course_grade_id, old_score, old_letter, new_score, new_letter, reason, requested_by)
         VALUES ($1, $2, $3, $4, $5, $6, $7) RETURNING *`,
        [grade.id, grade.score, grade.letter, score, letter, reason, lecturerId],
      )).rows[0];
    } catch (error) {
      if (error.code === '23505') throw pendingError();
      throw error;
    }
  });
  await writeAudit({
    userId: lecturerId, action: 'GRADE_REVISION_REQUESTED', entityType: 'grade_revision', entityId: row.id, ipAddress,
    metadata: { studentId, from: num(grade.score), to: score },
  });
  return {
    id: row.id,
    status: row.status,
    oldScore: num(row.old_score),
    oldLetter: row.old_letter.trim(),
    newScore: num(row.new_score),
    newLetter: row.new_letter.trim(),
    reason: row.reason,
  };
}

module.exports = { getFinalGrades, saveFinalGrade, submitFinalGrades, requestRevision };
