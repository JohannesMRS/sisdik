/**
 * Migrasi 12: sesi presensi, catatan kehadiran, dan percobaan kode. Database uji, di-rollback.
 */
const { openTestTransaction } = require('../helpers/test-db');
const {
  createUser, createPeriod, createClassGroup, createClass, createAttendanceSession,
} = require('../helpers/api-fixtures');

let db;
const suffix = Date.now().toString().slice(-6);
const ids = {};

async function errorCode(sql, params = []) {
  await db.client.query('SAVEPOINT m12');
  try {
    await db.client.query(sql, params);
    await db.client.query('RELEASE SAVEPOINT m12');
    return null;
  } catch (error) {
    await db.client.query('ROLLBACK TO SAVEPOINT m12');
    return error.code;
  }
}

const SESSION_SQL = `INSERT INTO attendance_sessions (class_id, meeting_number, code_hash, code_plain, opened_by, closes_at, closed_at)
  VALUES ($1, $2, repeat('a', 64), '123456', $3, now() + interval '15 minutes', $4)`;

beforeAll(async () => {
  db = await openTestTransaction();
  ids.period = await createPeriod(db, { startYear: 2097, term: 'ganjil', active: true });
  ids.group = await createClassGroup(db, { studyProgramCode: 'TRPL', cohortYear: 2096, section: 'A' });
  ids.l1 = await createUser(db, { identifier: `M12L${suffix}`, role: 'lecturer', fullName: 'Dosen M12' });
  ids.s1 = await createUser(db, { identifier: `M12S${suffix}`, role: 'student', fullName: 'Mhs', studyProgramCode: 'TRPL', cohortYear: 2096, classGroupId: ids.group });
  ids.course = (await db.client.query(
    `INSERT INTO courses (code, name, credits, semester, study_program_id)
     VALUES ($1, 'MK Presensi', 2, 3, (SELECT id FROM study_programs WHERE code = 'TRPL')) RETURNING id`, [`M12C${suffix}`],
  )).rows[0].id;
  ids.class = await createClass(db, {
    courseId: ids.course, classGroupId: ids.group, periodId: ids.period,
    lecturerIds: [ids.l1], coordinatorId: ids.l1, studentIds: [ids.s1],
  });
});
afterAll(async () => { if (db) await db.rollback(); });

describe('Migrasi 12', () => {
  test('fixture membuat sesi dengan kode 6 digit dan hash SHA-256', async () => {
    const session = await createAttendanceSession(db, { classId: ids.class, lecturerId: ids.l1, meetingNumber: 1, code: '042913', closed: true });
    expect(session.code).toBe('042913');
    const row = (await db.client.query('SELECT code_hash, code_plain, closed_at FROM attendance_sessions WHERE id = $1', [session.id])).rows[0];
    expect(row.code_hash).toBe(require('crypto').createHash('sha256').update(`${session.id}:042913`).digest('hex'));
    expect(row.code_plain).toBeNull();
    expect(row.closed_at).not.toBeNull();
  });

  test('satu sesi terbuka per kelas; nomor pertemuan unik dan 1–32', async () => {
    expect(await errorCode(SESSION_SQL, [ids.class, 2, ids.l1, null])).toBeNull();
    expect(await errorCode(SESSION_SQL, [ids.class, 3, ids.l1, null])).toBe('23505');
    expect(await errorCode(SESSION_SQL, [ids.class, 1, ids.l1, new Date()])).toBe('23505');
    expect(await errorCode(SESSION_SQL, [ids.class, 0, ids.l1, new Date()])).toBe('23514');
    expect(await errorCode(SESSION_SQL, [ids.class, 33, ids.l1, new Date()])).toBe('23514');
    expect(await errorCode(
      `INSERT INTO attendance_sessions (class_id, meeting_number, code_hash, code_plain, opened_by, closes_at) VALUES ($1, 9, repeat('a', 64), '12a456', $2, now())`,
      [ids.class, ids.l1],
    )).toBe('23514');
  });

  test('catatan: status valid, satu per mahasiswa per sesi; percobaan per mahasiswa', async () => {
    const session = await createAttendanceSession(db, { classId: ids.class, lecturerId: ids.l1, meetingNumber: 5, closed: true });
    const insert = (status, method = 'code') => errorCode(
      'INSERT INTO attendance_records (session_id, student_id, status, method) VALUES ($1, $2, $3, $4)',
      [session.id, ids.s1, status, method],
    );
    expect(await insert('terlambat')).toBe('23514');
    expect(await insert('hadir', 'qr')).toBe('23514');
    expect(await insert('hadir')).toBeNull();
    expect(await insert('izin', 'manual')).toBe('23505');
    expect(await errorCode('INSERT INTO attendance_attempts (session_id, student_id, attempts) VALUES ($1, $2, 1)', [session.id, ids.s1])).toBeNull();
    expect(await errorCode('INSERT INTO attendance_attempts (session_id, student_id, attempts) VALUES ($1, $2, 1)', [session.id, ids.s1])).toBe('23505');
  });
});
