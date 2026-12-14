/**
 * Fase 2B: sesi presensi sisi dosen — buka, daftar, detail, tutup, hapus, ubah status, rekap. Database uji, di-rollback.
 */
const crypto = require('crypto');
const request = require('supertest');
const { openTestTransaction } = require('../helpers/test-db');

let mockDb;
jest.mock('../../src/config/db', () => ({
  query: (...args) => mockDb.dbModule.query(...args),
  pool: { connect: (...args) => mockDb.dbModule.pool.connect(...args) },
  testConnection: (...args) => mockDb.dbModule.testConnection(...args),
}));

const app = require('../../src/app');
const {
  API, createUser, createPeriod, createClassGroup, createClass, createAttendanceSession, tokenFor, auth,
} = require('../helpers/api-fixtures');

const suffix = Date.now().toString().slice(-6);
const id = (name) => `AL${suffix}${name}`;
const ids = {};
const tokens = {};
const as = (who, req) => req.set(auth(tokens[who]));
const open = (who, body = {}, classId = ids.class) => as(who, request(app).post(`${API}/lecturer/classes/${classId}/attendance-sessions`)).send(body);
const sql = (text, params) => mockDb.client.query(text, params);

beforeAll(async () => {
  mockDb = await openTestTransaction();
  const period = await createPeriod(mockDb, { startYear: 2098, term: 'ganjil', active: true });
  const group = await createClassGroup(mockDb, { studyProgramCode: 'TRPL', cohortYear: 2097, section: 'A' });
  ids.l1 = await createUser(mockDb, { identifier: id('L1'), role: 'lecturer', fullName: 'Dosen Koordinator' });
  ids.l2 = await createUser(mockDb, { identifier: id('L2'), role: 'lecturer', fullName: 'Dosen Luar' });
  const student = (n, name) => createUser(mockDb, {
    identifier: id(`S${n}`), role: 'student', fullName: name, studyProgramCode: 'TRPL', cohortYear: 2097, classGroupId: group,
  });
  ids.s1 = await student(1, 'Ani');
  ids.s2 = await student(2, 'Budi');
  ids.s3 = await student(3, 'Cici');
  const course = (await sql(
    `INSERT INTO courses (code, name, credits, semester, study_program_id)
     VALUES ($1, 'MK Presensi', 2, 3, (SELECT id FROM study_programs WHERE code = 'TRPL')) RETURNING id`, [id('C')],
  )).rows[0].id;
  ids.class = await createClass(mockDb, {
    courseId: course, classGroupId: group, periodId: period, lecturerIds: [ids.l1], coordinatorId: ids.l1, studentIds: [ids.s1, ids.s2, ids.s3],
  });
  const course2 = (await sql(
    `INSERT INTO courses (code, name, credits, semester, study_program_id)
     VALUES ($1, 'MK Rekap', 2, 3, (SELECT id FROM study_programs WHERE code = 'TRPL')) RETURNING id`, [id('R')],
  )).rows[0].id;
  ids.recapClass = await createClass(mockDb, {
    courseId: course2, classGroupId: group, periodId: period, lecturerIds: [ids.l1], coordinatorId: ids.l1, studentIds: [ids.s1, ids.s2, ids.s3],
  });
  tokens.l1 = await tokenFor(app, id('L1'));
  tokens.l2 = await tokenFor(app, id('L2'));
  tokens.s1 = await tokenFor(app, id('S1'));
});
afterAll(async () => { if (mockDb) await mockDb.rollback(); });

describe('Membuka sesi', () => {
  test('201 dengan kode 6 digit; hash cocok; audit tanpa kode; pertemuan bawaan 1', async () => {
    const res = await open('l1', { durationMinutes: 10, requireFace: false });
    expect(res.status).toBe(201);
    const { id: sessionId, code, meetingNumber, closesAt } = res.body.data;
    expect(code).toMatch(/^[0-9]{6}$/);
    expect(meetingNumber).toBe(1);
    const minutes = (new Date(closesAt) - Date.now()) / 60000;
    expect(minutes).toBeGreaterThan(9);
    expect(minutes).toBeLessThanOrEqual(10.1);
    const row = (await sql('SELECT code_hash FROM attendance_sessions WHERE id = $1', [sessionId])).rows[0];
    expect(row.code_hash).toBe(crypto.createHash('sha256').update(`${sessionId}:${code}`).digest('hex'));
    const audit = (await sql(`SELECT metadata FROM audit_logs WHERE action = 'ATTENDANCE_SESSION_OPENED' AND entity_id = $1`, [sessionId])).rows[0];
    expect(JSON.stringify(audit.metadata)).not.toContain(code);
    ids.session1 = sessionId;
    ids.code1 = code;
  });

  test('sesi kedua saat masih terbuka → 409 SESSION_ALREADY_OPEN', async () => {
    const res = await open('l1');
    expect(res.status).toBe(409);
    expect(res.body.error.code).toBe('SESSION_ALREADY_OPEN');
  });

  test('daftar sesi memuat openSession dengan kode', async () => {
    const res = await as('l1', request(app).get(`${API}/lecturer/classes/${ids.class}/attendance-sessions`));
    expect(res.status).toBe(200);
    expect(res.body.data.openSession).toMatchObject({ id: ids.session1, code: ids.code1, meetingNumber: 1 });
    expect(res.body.data.sessions[0]).toMatchObject({ id: ids.session1, isOpen: true, counts: { hadir: 0, belum: 3 } });
  });

  test('sesi kedaluwarsa dianggap tertutup → sesi baru boleh; pertemuan bawaan = maks + 1', async () => {
    await sql(`UPDATE attendance_sessions SET closes_at = now() - interval '1 minute' WHERE id = $1`, [ids.session1]);
    const res = await open('l1');
    expect(res.status).toBe(201);
    expect(res.body.data.meetingNumber).toBe(2);
    const old = (await sql('SELECT closed_at, code_plain FROM attendance_sessions WHERE id = $1', [ids.session1])).rows[0];
    expect(old.closed_at).not.toBeNull();
    expect(old.code_plain).toBeNull();
    ids.session2 = res.body.data.id;
  });

  test.each([[{ durationMinutes: 4 }], [{ durationMinutes: 61 }], [{ meetingNumber: 33 }], [{ requireFace: 'ya' }]])(
    'input tidak valid %p → 400', async (body) => {
      await as('l1', request(app).post(`${API}/lecturer/attendance-sessions/${ids.session2}/close`));
      const res = await open('l1', body);
      expect(res.status).toBe(400);
    },
  );

  test('nomor pertemuan bentrok → 409 MEETING_EXISTS', async () => {
    const res = await open('l1', { meetingNumber: 1 });
    expect(res.status).toBe(409);
    expect(res.body.error.code).toBe('MEETING_EXISTS');
  });

  test('dosen bukan pengampu → 404 + ACCESS_DENIED; mahasiswa → 403', async () => {
    expect((await open('l2')).status).toBe(404);
    const audit = await sql(`SELECT 1 FROM audit_logs WHERE action = 'ACCESS_DENIED' AND user_id = $1 AND entity_id = $2`, [ids.l2, ids.class]);
    expect(audit.rowCount).toBe(1);
    expect((await open('s1')).status).toBe(403);
    expect((await as('l2', request(app).get(`${API}/lecturer/attendance-sessions/${ids.session2}`))).status).toBe(404);
  });
});

describe('Detail, tutup, status, hapus', () => {
  test('tutup → kode dihapus; detail: tanpa catatan = alpa', async () => {
    const opened = await open('l1', { meetingNumber: 3 });
    ids.session3 = opened.body.data.id;
    await sql(`INSERT INTO attendance_records (session_id, student_id, status, method) VALUES ($1, $2, 'hadir', 'code')`, [ids.session3, ids.s1]);
    const live = await as('l1', request(app).get(`${API}/lecturer/attendance-sessions/${ids.session3}`));
    expect(live.body.data.code).toBe(opened.body.data.code);
    expect(live.body.data.students.find((s) => s.name === 'Budi').status).toBeNull();

    const closed = await as('l1', request(app).post(`${API}/lecturer/attendance-sessions/${ids.session3}/close`));
    expect(closed.status).toBe(200);
    const after = await as('l1', request(app).get(`${API}/lecturer/attendance-sessions/${ids.session3}`));
    expect(after.body.data.code).toBeNull();
    expect(after.body.data.isOpen).toBe(false);
    const byName = Object.fromEntries(after.body.data.students.map((s) => [s.name, s.status]));
    expect(byName).toEqual({ Ani: 'hadir', Budi: 'alpa', Cici: 'alpa' });
  });

  test('ubah status → manual + audit {from, to}; status tidak valid → 400', async () => {
    const url = `${API}/lecturer/attendance-sessions/${ids.session3}/students/${ids.s2}`;
    const res = await as('l1', request(app).put(url)).send({ status: 'izin' });
    expect(res.status).toBe(200);
    const row = (await sql('SELECT status, method, updated_by FROM attendance_records WHERE session_id = $1 AND student_id = $2', [ids.session3, ids.s2])).rows[0];
    expect(row).toEqual({ status: 'izin', method: 'manual', updated_by: ids.l1 });
    const audit = (await sql(`SELECT metadata FROM audit_logs WHERE action = 'ATTENDANCE_STATUS_CHANGED' AND entity_id = $1`, [ids.session3])).rows;
    expect(audit.map((a) => a.metadata)).toEqual([{ studentId: ids.s2, from: 'alpa', to: 'izin' }]);
    expect((await as('l1', request(app).put(url)).send({ status: 'bolos' })).status).toBe(400);
  });

  test('hapus sesi bercatatan → 409; sesi kosong → 200', async () => {
    const del = (sid) => as('l1', request(app).delete(`${API}/lecturer/attendance-sessions/${sid}`));
    const blocked = await del(ids.session3);
    expect(blocked.status).toBe(409);
    expect(blocked.body.error.code).toBe('SESSION_HAS_RECORDS');
    expect((await del(ids.session2)).status).toBe(200);
    expect((await sql('SELECT 1 FROM attendance_sessions WHERE id = $1', [ids.session2])).rowCount).toBe(0);
  });
});

describe('Rekap', () => {
  test('H/I/S/A dan persen = hadir ÷ sesi tertutup; sesi terbuka tidak dihitung', async () => {
    const s1 = await createAttendanceSession(mockDb, { classId: ids.recapClass, lecturerId: ids.l1, meetingNumber: 1, closed: true });
    const s2 = await createAttendanceSession(mockDb, { classId: ids.recapClass, lecturerId: ids.l1, meetingNumber: 2, closed: true });
    await createAttendanceSession(mockDb, { classId: ids.recapClass, lecturerId: ids.l1, meetingNumber: 3 });
    const record = (sid, student, status) => sql(
      `INSERT INTO attendance_records (session_id, student_id, status, method) VALUES ($1, $2, $3, 'code')`, [sid, student, status],
    );
    await record(s1.id, ids.s1, 'hadir');
    await record(s2.id, ids.s1, 'hadir');
    await record(s1.id, ids.s2, 'hadir');
    await record(s2.id, ids.s2, 'sakit');
    const res = await as('l1', request(app).get(`${API}/lecturer/classes/${ids.recapClass}/attendance-recap`));
    expect(res.status).toBe(200);
    expect(res.body.data.sessions.map((s) => s.meetingNumber)).toEqual([1, 2]);
    const byName = Object.fromEntries(res.body.data.students.map((s) => [s.name, s]));
    expect(byName.Ani).toMatchObject({ hadir: 2, izin: 0, sakit: 0, alpa: 0, percent: 100 });
    expect(byName.Budi).toMatchObject({ hadir: 1, sakit: 1, alpa: 0, percent: 50 });
    expect(byName.Cici).toMatchObject({ hadir: 0, alpa: 2, percent: 0 });
    expect(byName.Budi.statuses).toEqual({ [s1.id]: 'hadir', [s2.id]: 'sakit' });
  });
});
