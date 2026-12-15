/**
 * Presensi kelas (Fase 2B). Kode 6 digit tetap selama sesi; hanya dosen pengampu yang melihat kodenya.
 * Sesi kedaluwarsa ditutup saat terdeteksi (tanpa cron). Anggota tanpa catatan pada sesi tertutup = alpa.
 */
const crypto = require('crypto');
const { query, pool } = require('../../config/db');
const { publicError } = require('../../middlewares/authenticate');
const { writeAudit } = require('../../utils/audit');

const MAX_CODE_ATTEMPTS = 5;

const hashCode = (sessionId, code) => crypto.createHash('sha256').update(`${sessionId}:${code}`).digest('hex');
const newCode = () => String(crypto.randomInt(0, 1_000_000)).padStart(6, '0');

async function denied(userId, ipAddress, entityType, entityId, message) {
  await writeAudit({ userId, action: 'ACCESS_DENIED', entityType, entityId, ipAddress });
  return publicError(404, 'NOT_FOUND', message);
}

async function withTransaction(fn) {
  const client = await pool.connect();
  try {
    await client.query('BEGIN');
    const result = await fn(client);
    await client.query('COMMIT');
    return result;
  } catch (error) {
    await client.query('ROLLBACK');
    throw error;
  } finally {
    client.release();
  }
}

/** Tutup sesi yang sudah lewat `closes_at` (kode polos dihapus). */
async function expireSessions(classId) {
  await query(
    `UPDATE attendance_sessions SET closed_at = closes_at, code_plain = NULL
     WHERE class_id = $1 AND closed_at IS NULL AND closes_at <= now()`,
    [classId],
  );
}

async function lecturerClass(lecturerId, classId, ipAddress) {
  const result = await query(
    `SELECT c.id, ap.is_active AS period_active
     FROM classes c
     JOIN class_lecturers cl ON cl.class_id = c.id AND cl.lecturer_id = $1
     JOIN academic_periods ap ON ap.id = c.academic_period_id
     WHERE c.id = $2`,
    [lecturerId, classId],
  );
  if (!result.rows[0]) throw await denied(lecturerId, ipAddress, 'class', classId, 'Kelas tidak ditemukan.');
  return result.rows[0];
}

async function lecturerSession(lecturerId, sessionId, ipAddress) {
  const found = await query(
    `SELECT s.class_id FROM attendance_sessions s
     JOIN class_lecturers cl ON cl.class_id = s.class_id AND cl.lecturer_id = $1
     WHERE s.id = $2`,
    [lecturerId, sessionId],
  );
  if (!found.rows[0]) throw await denied(lecturerId, ipAddress, 'attendance_session', sessionId, 'Sesi presensi tidak ditemukan.');
  await expireSessions(found.rows[0].class_id);
  const result = await query('SELECT * FROM attendance_sessions WHERE id = $1', [sessionId]);
  return result.rows[0];
}

const isOpen = (row) => row.closed_at === null;

const toSession = (row) => ({
  id: row.id,
  meetingNumber: row.meeting_number,
  requireFace: row.require_face,
  openedAt: row.opened_at,
  closesAt: row.closes_at,
  closedAt: row.closed_at,
  isOpen: isOpen(row),
});

/** Anggota aktif + siapa pun yang sudah punya catatan di sesi-sesi tersebut (mis. sudah dikeluarkan). */
async function rosterFor(classId, sessionIds) {
  const result = await query(
    `SELECT st.user_id AS student_id, st.full_name, u.identifier AS nim
     FROM students st JOIN users u ON u.id = st.user_id
     WHERE st.user_id IN (
       SELECT student_id FROM class_members WHERE class_id = $1 AND removed_at IS NULL
       UNION SELECT student_id FROM attendance_records WHERE session_id = ANY($2::uuid[])
     )
     ORDER BY st.full_name`,
    [classId, sessionIds],
  );
  return result.rows;
}

async function recordsFor(sessionIds) {
  const result = await query(
    'SELECT session_id, student_id, status, method, recorded_at FROM attendance_records WHERE session_id = ANY($1::uuid[])',
    [sessionIds],
  );
  const map = new Map();
  for (const row of result.rows) map.set(`${row.session_id}:${row.student_id}`, row);
  return map;
}

/** Status efektif: catatan, atau alpa bila sesi sudah tutup, atau null (belum mengisi, sesi terbuka). */
const effectiveStatus = (session, record) => record?.status ?? (isOpen(session) ? null : 'alpa');

async function openSession(lecturerId, classId, { meetingNumber, durationMinutes, requireFace }, ipAddress) {
  const klass = await lecturerClass(lecturerId, classId, ipAddress);
  if (!klass.period_active) throw publicError(400, 'PERIOD_NOT_ACTIVE', 'Presensi hanya bisa dibuka untuk kelas pada periode aktif.');
  await expireSessions(classId);
  const current = await query('SELECT 1 FROM attendance_sessions WHERE class_id = $1 AND closed_at IS NULL', [classId]);
  if (current.rowCount) throw publicError(409, 'SESSION_ALREADY_OPEN', 'Masih ada sesi presensi yang terbuka di kelas ini.');
  const next = await query('SELECT COALESCE(MAX(meeting_number), 0) + 1 AS next FROM attendance_sessions WHERE class_id = $1', [classId]);
  const meeting = meetingNumber ?? Number(next.rows[0].next);
  if (meeting > 32) throw publicError(400, 'VALIDATION_ERROR', 'Pertemuan maksimal 32.');
  const taken = await query('SELECT 1 FROM attendance_sessions WHERE class_id = $1 AND meeting_number = $2', [classId, meeting]);
  if (taken.rowCount) throw publicError(409, 'MEETING_EXISTS', `Presensi pertemuan ke-${meeting} sudah ada.`);

  const sessionId = crypto.randomUUID();
  const code = newCode();
  const row = await withTransaction(async (client) => {
    try {
      const inserted = await client.query(
        `INSERT INTO attendance_sessions (id, class_id, meeting_number, code_hash, code_plain, require_face, opened_by, closes_at)
         VALUES ($1, $2, $3, $4, $5, $6, $7, now() + $8 * interval '1 minute') RETURNING *`,
        [sessionId, classId, meeting, hashCode(sessionId, code), code, requireFace, lecturerId, durationMinutes],
      );
      return inserted.rows[0];
    } catch (error) {
      if (error.code === '23505' && error.constraint === 'uq_attendance_open_session') {
        throw publicError(409, 'SESSION_ALREADY_OPEN', 'Masih ada sesi presensi yang terbuka di kelas ini.');
      }
      if (error.code === '23505') throw publicError(409, 'MEETING_EXISTS', `Presensi pertemuan ke-${meeting} sudah ada.`);
      throw error;
    }
  });
  await writeAudit({
    userId: lecturerId, action: 'ATTENDANCE_SESSION_OPENED', entityType: 'attendance_session', entityId: sessionId, ipAddress,
    metadata: { classId, meetingNumber: meeting, durationMinutes, requireFace },
  });
  return { ...toSession(row), code };
}

async function listSessions(lecturerId, classId, ipAddress) {
  await lecturerClass(lecturerId, classId, ipAddress);
  await expireSessions(classId);
  const sessions = (await query('SELECT * FROM attendance_sessions WHERE class_id = $1 ORDER BY meeting_number', [classId])).rows;
  const ids = sessions.map((row) => row.id);
  const [roster, records] = await Promise.all([rosterFor(classId, ids), recordsFor(ids)]);
  const open = sessions.find(isOpen);
  return {
    openSession: open ? { ...toSession(open), code: open.code_plain } : null,
    sessions: sessions.map((session) => {
      const counts = { hadir: 0, izin: 0, sakit: 0, alpa: 0, belum: 0 };
      for (const student of roster) {
        const status = effectiveStatus(session, records.get(`${session.id}:${student.student_id}`));
        counts[status ?? 'belum'] += 1;
      }
      return { ...toSession(session), counts };
    }),
  };
}

async function getSession(lecturerId, sessionId, ipAddress) {
  const session = await lecturerSession(lecturerId, sessionId, ipAddress);
  const [roster, records] = await Promise.all([rosterFor(session.class_id, [sessionId]), recordsFor([sessionId])]);
  return {
    ...toSession(session),
    classId: session.class_id,
    code: isOpen(session) ? session.code_plain : null,
    students: roster.map((student) => {
      const record = records.get(`${sessionId}:${student.student_id}`);
      return {
        studentId: student.student_id,
        name: student.full_name,
        nim: student.nim,
        status: effectiveStatus(session, record),
        method: record?.method ?? null,
        recordedAt: record?.recorded_at ?? null,
      };
    }),
  };
}

async function closeSession(lecturerId, sessionId, ipAddress) {
  const session = await lecturerSession(lecturerId, sessionId, ipAddress);
  if (isOpen(session)) {
    await query('UPDATE attendance_sessions SET closed_at = now(), code_plain = NULL WHERE id = $1 AND closed_at IS NULL', [sessionId]);
    await writeAudit({ userId: lecturerId, action: 'ATTENDANCE_SESSION_CLOSED', entityType: 'attendance_session', entityId: sessionId, ipAddress });
  }
  return getSession(lecturerId, sessionId, ipAddress);
}

async function deleteSession(lecturerId, sessionId, ipAddress) {
  const session = await lecturerSession(lecturerId, sessionId, ipAddress);
  const records = await query('SELECT 1 FROM attendance_records WHERE session_id = $1 LIMIT 1', [sessionId]);
  if (records.rowCount) throw publicError(409, 'SESSION_HAS_RECORDS', 'Sesi sudah memiliki catatan kehadiran dan tidak dapat dihapus.');
  await query('DELETE FROM attendance_sessions WHERE id = $1', [sessionId]);
  await writeAudit({
    userId: lecturerId, action: 'ATTENDANCE_SESSION_DELETED', entityType: 'attendance_session', entityId: sessionId, ipAddress,
    metadata: { classId: session.class_id, meetingNumber: session.meeting_number },
  });
  return { id: sessionId };
}

async function setStatus(lecturerId, sessionId, studentId, status, ipAddress) {
  const session = await lecturerSession(lecturerId, sessionId, ipAddress);
  const roster = await rosterFor(session.class_id, [sessionId]);
  if (!roster.some((row) => row.student_id === studentId)) throw publicError(404, 'NOT_FOUND', 'Mahasiswa tidak ditemukan di kelas ini.');
  const records = await recordsFor([sessionId]);
  const from = effectiveStatus(session, records.get(`${sessionId}:${studentId}`));
  await query(
    `INSERT INTO attendance_records (session_id, student_id, status, method, updated_by)
     VALUES ($1, $2, $3, 'manual', $4)
     ON CONFLICT (session_id, student_id) DO UPDATE
       SET status = EXCLUDED.status, method = 'manual', updated_by = EXCLUDED.updated_by, updated_at = now()`,
    [sessionId, studentId, status, lecturerId],
  );
  await writeAudit({
    userId: lecturerId, action: 'ATTENDANCE_STATUS_CHANGED', entityType: 'attendance_session', entityId: sessionId, ipAddress,
    metadata: { studentId, from, to: status },
  });
  return { studentId, status };
}

/** Ringkasan satu mahasiswa atas sesi-sesi tertutup: H/I/S/A dan persen hadir. */
function summarize(sessions, records, studentId) {
  const summary = { hadir: 0, izin: 0, sakit: 0, alpa: 0 };
  const statuses = {};
  for (const session of sessions) {
    const status = effectiveStatus(session, records.get(`${session.id}:${studentId}`));
    statuses[session.id] = status;
    summary[status] += 1;
  }
  const percent = sessions.length ? Math.round((summary.hadir / sessions.length) * 100) : 0;
  return { statuses, ...summary, percent };
}

async function closedSessionsOf(classId) {
  await expireSessions(classId);
  return (await query(
    'SELECT * FROM attendance_sessions WHERE class_id = $1 AND closed_at IS NOT NULL ORDER BY meeting_number', [classId],
  )).rows;
}

async function getRecap(lecturerId, classId, ipAddress) {
  await lecturerClass(lecturerId, classId, ipAddress);
  const sessions = await closedSessionsOf(classId);
  const ids = sessions.map((row) => row.id);
  const [roster, records] = await Promise.all([rosterFor(classId, ids), recordsFor(ids)]);
  return {
    sessions: sessions.map((row) => ({ id: row.id, meetingNumber: row.meeting_number, openedAt: row.opened_at })),
    students: roster.map((student) => ({
      studentId: student.student_id, name: student.full_name, nim: student.nim, ...summarize(sessions, records, student.student_id),
    })),
  };
}

/* ---------- Mahasiswa ---------- */

async function memberClass(studentId, classId, ipAddress) {
  const found = await query(
    'SELECT 1 FROM class_members WHERE class_id = $1 AND student_id = $2 AND removed_at IS NULL',
    [classId, studentId],
  );
  if (!found.rowCount) throw await denied(studentId, ipAddress, 'class', classId, 'Kelas tidak ditemukan.');
}

async function memberSession(studentId, sessionId, ipAddress) {
  const found = await query(
    `SELECT s.class_id FROM attendance_sessions s
     JOIN class_members cm ON cm.class_id = s.class_id AND cm.student_id = $1 AND cm.removed_at IS NULL
     WHERE s.id = $2`,
    [studentId, sessionId],
  );
  if (!found.rows[0]) throw await denied(studentId, ipAddress, 'attendance_session', sessionId, 'Sesi presensi tidak ditemukan.');
  await expireSessions(found.rows[0].class_id);
  return (await query('SELECT * FROM attendance_sessions WHERE id = $1', [sessionId])).rows[0];
}

const alreadyRecorded = () => publicError(409, 'ALREADY_RECORDED', 'Presensi Anda untuk sesi ini sudah tercatat.');

/**
 * Urutan: sesi terbuka → belum tercatat → batas percobaan → kode → wajah (bila wajib).
 * Kode dicek sebelum wajah, sehingga gagal wajah tidak menambah percobaan kode.
 */
async function checkIn(studentId, sessionId, { code, challengeId, selfie, selfieTurn }, ipAddress) {
  const session = await memberSession(studentId, sessionId, ipAddress);
  if (!isOpen(session)) throw publicError(400, 'SESSION_CLOSED', 'Sesi presensi sudah ditutup.');
  const existing = await query('SELECT 1 FROM attendance_records WHERE session_id = $1 AND student_id = $2', [sessionId, studentId]);
  if (existing.rowCount) throw alreadyRecorded();
  const tried = await query('SELECT attempts FROM attendance_attempts WHERE session_id = $1 AND student_id = $2', [sessionId, studentId]);
  if ((tried.rows[0]?.attempts ?? 0) >= MAX_CODE_ATTEMPTS) {
    throw publicError(429, 'TOO_MANY_ATTEMPTS', 'Terlalu banyak kode salah. Hubungi dosen untuk dicatat manual.');
  }

  const given = hashCode(sessionId, code);
  if (!crypto.timingSafeEqual(Buffer.from(given), Buffer.from(session.code_hash))) {
    const counted = await query(
      `INSERT INTO attendance_attempts (session_id, student_id, attempts) VALUES ($1, $2, 1)
       ON CONFLICT (session_id, student_id) DO UPDATE SET attempts = attendance_attempts.attempts + 1
       RETURNING attempts`,
      [sessionId, studentId],
    );
    await writeAudit({
      userId: studentId, action: 'ATTENDANCE_CODE_FAILED', entityType: 'attendance_session', entityId: sessionId, ipAddress,
      metadata: { attempts: counted.rows[0].attempts },
    });
    throw publicError(400, 'INVALID_CODE', 'Kode presensi salah.');
  }

  let method = 'code';
  if (session.require_face) {
    if (!challengeId || !selfie || !selfieTurn) {
      throw publicError(400, 'FACE_REQUIRED', 'Sesi ini mewajibkan verifikasi wajah.');
    }
    // require saat dipanggil: auth/service berada di rantai require melingkar (auth → grades → attendance).
    await require('../auth/service').matchFaceForUser(studentId, challengeId, selfie, selfieTurn);
    method = 'code_face';
  }

  const row = await withTransaction(async (client) => {
    const inserted = await client.query(
      `INSERT INTO attendance_records (session_id, student_id, status, method) VALUES ($1, $2, 'hadir', $3)
       ON CONFLICT (session_id, student_id) DO NOTHING RETURNING status, method, recorded_at`,
      [sessionId, studentId, method],
    );
    return inserted.rows[0];
  });
  if (!row) throw alreadyRecorded();
  await writeAudit({
    userId: studentId, action: 'ATTENDANCE_RECORDED', entityType: 'attendance_session', entityId: sessionId, ipAddress,
    metadata: { method },
  });
  return { status: row.status, method: row.method, recordedAt: row.recorded_at };
}

async function getStudentAttendance(studentId, classId, ipAddress) {
  await memberClass(studentId, classId, ipAddress);
  await expireSessions(classId);
  const open = (await query('SELECT * FROM attendance_sessions WHERE class_id = $1 AND closed_at IS NULL', [classId])).rows[0];
  const sessions = await closedSessionsOf(classId);
  const ids = sessions.map((row) => row.id).concat(open ? [open.id] : []);
  const records = await recordsFor(ids);
  const summary = summarize(sessions, records, studentId);
  return {
    openSession: open ? {
      id: open.id,
      meetingNumber: open.meeting_number,
      requireFace: open.require_face,
      closesAt: open.closes_at,
      recorded: records.get(`${open.id}:${studentId}`)?.status ?? null,
    } : null,
    history: sessions.map((row) => ({ meetingNumber: row.meeting_number, openedAt: row.opened_at, status: summary.statuses[row.id] })),
    summary: { hadir: summary.hadir, izin: summary.izin, sakit: summary.sakit, alpa: summary.alpa, percent: summary.percent },
  };
}

module.exports = {
  hashCode, expireSessions, effectiveStatus, summarize, closedSessionsOf, recordsFor, withTransaction,
  openSession, listSessions, getSession, closeSession, deleteSession, setStatus, getRecap,
  checkIn, getStudentAttendance,
};
