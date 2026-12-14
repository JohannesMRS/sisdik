/**
 * Fase 2B: presensi sisi mahasiswa — check-in kode (+ wajah opsional) dan ringkasan. Database uji, di-rollback.
 * Face service di-mock lewat global.fetch.
 */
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
const id = (name) => `AS${suffix}${name}`;
const ids = {};
const tokens = {};
const sql = (text, params) => mockDb.client.query(text, params);
const jpeg = Buffer.from([0xff, 0xd8, 0xff, 0xe0, 0, 0x10, 0x4a, 0x46, 0x49, 0x46, 0, 0xff, 0xd9]);
const realFetch = global.fetch;

const checkIn = (who, sessionId, code) => request(app)
  .post(`${API}/student/attendance-sessions/${sessionId}/check-in`).set(auth(tokens[who])).send({ code });

async function newChallenge() {
  const response = await request(app).post(`${API}/auth/face/challenge`);
  return response.body.data.challengeId;
}

async function faceCheckIn(who, sessionId, code) {
  const challengeId = await newChallenge();
  return request(app)
    .post(`${API}/student/attendance-sessions/${sessionId}/check-in`).set(auth(tokens[who]))
    .field('code', code)
    .field('challengeId', challengeId)
    .attach('selfie', jpeg, { filename: 'a.jpg', contentType: 'image/jpeg' })
    .attach('selfieTurn', jpeg, { filename: 'b.jpg', contentType: 'image/jpeg' });
}

const mockFace = (result) => {
  global.fetch = jest.fn().mockResolvedValue({ ok: true, status: 200, json: async () => result });
};
const enroll = (studentId, hex) => sql(
  "INSERT INTO face_credentials (user_id, embedding, model_version) VALUES ($1, decode($2, 'hex'), 'uji')", [studentId, hex],
);
let meeting = 0;
// Satu kelas hanya boleh punya satu sesi terbuka: tutup yang lama dulu.
const session = async (opts = {}) => {
  await sql('UPDATE attendance_sessions SET closed_at = now(), code_plain = NULL WHERE class_id = $1 AND closed_at IS NULL', [ids.class]);
  return createAttendanceSession(mockDb, { classId: ids.class, lecturerId: ids.l1, meetingNumber: ++meeting, ...opts });
};
const attempts = async (sessionId, studentId) => (await sql(
  'SELECT attempts FROM attendance_attempts WHERE session_id = $1 AND student_id = $2', [sessionId, studentId],
)).rows[0]?.attempts ?? 0;

beforeAll(async () => {
  mockDb = await openTestTransaction();
  const period = await createPeriod(mockDb, { startYear: 2097, term: 'ganjil', active: true });
  const group = await createClassGroup(mockDb, { studyProgramCode: 'TRPL', cohortYear: 2096, section: 'A' });
  ids.l1 = await createUser(mockDb, { identifier: id('L1'), role: 'lecturer', fullName: 'Dosen Presensi' });
  const student = (n, name) => createUser(mockDb, {
    identifier: id(`S${n}`), role: 'student', fullName: name, studyProgramCode: 'TRPL', cohortYear: 2096, classGroupId: group,
  });
  for (const n of [1, 2, 3, 4, 5]) ids[`s${n}`] = await student(n, `Mhs ${n}`);
  const course = (await sql(
    `INSERT INTO courses (code, name, credits, semester, study_program_id)
     VALUES ($1, 'MK Check-in', 2, 3, (SELECT id FROM study_programs WHERE code = 'TRPL')) RETURNING id`, [id('C')],
  )).rows[0].id;
  ids.class = await createClass(mockDb, {
    courseId: course, classGroupId: group, periodId: period, lecturerIds: [ids.l1], coordinatorId: ids.l1,
    studentIds: [ids.s1, ids.s2, ids.s3, ids.s4],
  });
  // s4 dikeluarkan; s5 bukan anggota.
  await sql('UPDATE class_members SET removed_at = now() WHERE class_id = $1 AND student_id = $2', [ids.class, ids.s4]);
  await enroll(ids.s2, 'aabb');
  await enroll(ids.s3, 'ccdd');
  for (const n of [1, 2, 3, 4, 5]) tokens[`s${n}`] = await tokenFor(app, id(`S${n}`));
});
afterEach(() => { global.fetch = realFetch; });
afterAll(async () => { if (mockDb) await mockDb.rollback(); });

describe('Check-in kode', () => {
  it('kode benar → 201 hadir/code, lalu 409 bila diulang', async () => {
    const s = await session();
    const res = await checkIn('s1', s.id, s.code);
    expect(res.status).toBe(201);
    expect(res.body.data).toMatchObject({ status: 'hadir', method: 'code' });
    expect(res.body.data.recordedAt).toBeTruthy();
    const again = await checkIn('s1', s.id, s.code);
    expect(again.status).toBe(409);
    expect(again.body.error.code).toBe('ALREADY_RECORDED');
    const audit = await sql("SELECT metadata FROM audit_logs WHERE user_id = $1 AND action = 'ATTENDANCE_RECORDED'", [ids.s1]);
    expect(audit.rows[0].metadata).toMatchObject({ method: 'code' });
  });

  it('kode salah → 400 INVALID_CODE; ke-6 → 429 meski benar', async () => {
    const s = await session();
    for (let i = 1; i <= 5; i += 1) {
      const res = await checkIn('s1', s.id, '000000' === s.code ? '111111' : '000000');
      expect(res.status).toBe(400);
      expect(res.body.error.code).toBe('INVALID_CODE');
    }
    expect(await attempts(s.id, ids.s1)).toBe(5);
    const sixth = await checkIn('s1', s.id, s.code);
    expect(sixth.status).toBe(429);
    expect(sixth.body.error.code).toBe('TOO_MANY_ATTEMPTS');
    const audit = await sql("SELECT count(*)::int AS n FROM audit_logs WHERE user_id = $1 AND action = 'ATTENDANCE_CODE_FAILED'", [ids.s1]);
    expect(audit.rows[0].n).toBeGreaterThanOrEqual(5);
  });

  it('format kode tidak valid → 400 VALIDATION_ERROR', async () => {
    const s = await session();
    const res = await checkIn('s1', s.id, '12ab');
    expect(res.status).toBe(400);
    expect(res.body.error.code).toBe('VALIDATION_ERROR');
  });

  it('sesi tertutup / kedaluwarsa → 400 SESSION_CLOSED', async () => {
    const closed = await session({ closed: true });
    const res = await checkIn('s1', closed.id, '123456');
    expect(res.status).toBe(400);
    expect(res.body.error.code).toBe('SESSION_CLOSED');

    const expiring = await session();
    await sql("UPDATE attendance_sessions SET opened_at = now() - interval '20 minutes', closes_at = now() - interval '1 minute' WHERE id = $1", [expiring.id]);
    const late = await checkIn('s1', expiring.id, expiring.code);
    expect(late.status).toBe(400);
    expect(late.body.error.code).toBe('SESSION_CLOSED');
  });

  it('bukan anggota atau sudah dikeluarkan → 404', async () => {
    const s = await session();
    expect((await checkIn('s5', s.id, s.code)).status).toBe(404);
    expect((await checkIn('s4', s.id, s.code)).status).toBe(404);
    expect((await checkIn('s1', '00000000-0000-4000-8000-000000000000', s.code)).status).toBe(404);
    await sql('DELETE FROM attendance_sessions WHERE id = $1', [s.id]);
  });

  it('check-in bersamaan → satu 201, satu 409', async () => {
    const s = await session();
    const results = await Promise.all([checkIn('s3', s.id, s.code), checkIn('s3', s.id, s.code)]);
    expect(results.map((r) => r.status).sort()).toEqual([201, 409]);
  });
});

describe('Check-in dengan wajah', () => {
  it('wajib wajah tanpa foto → 400 FACE_REQUIRED', async () => {
    const s = await session({ requireFace: true });
    const res = await checkIn('s2', s.id, s.code);
    expect(res.status).toBe(400);
    expect(res.body.error.code).toBe('FACE_REQUIRED');
  });

  it('belum enrol → 400 FACE_NOT_ENROLLED', async () => {
    const s = await session({ requireFace: true });
    mockFace({ verified: true, liveness: true });
    const res = await faceCheckIn('s1', s.id, s.code);
    expect(res.status).toBe(400);
    expect(res.body.error.code).toBe('FACE_NOT_ENROLLED');
  });

  it('cocok + liveness → 201 code_face, memakai embedding milik pengguna login', async () => {
    const s = await session({ requireFace: true });
    mockFace({ verified: true, liveness: true });
    const res = await faceCheckIn('s2', s.id, s.code);
    expect(res.status).toBe(201);
    expect(res.body.data).toMatchObject({ status: 'hadir', method: 'code_face' });
    const body = global.fetch.mock.calls[0][1].body;
    expect(body.get('embedding')).toBe('aabb');
  });

  it('wajah tidak cocok → 401 dan percobaan kode tidak bertambah', async () => {
    const s = await session({ requireFace: true });
    mockFace({ verified: false, liveness: true });
    const res = await faceCheckIn('s3', s.id, s.code);
    expect(res.status).toBe(401);
    expect(res.body.error.code).toBe('FACE_INVALID');
    expect(await attempts(s.id, ids.s3)).toBe(0);
  });

  it('liveness gagal → 401 FACE_LIVENESS_FAILED', async () => {
    const s = await session({ requireFace: true });
    mockFace({ verified: true, liveness: false });
    const res = await faceCheckIn('s3', s.id, s.code);
    expect(res.status).toBe(401);
    expect(res.body.error.code).toBe('FACE_LIVENESS_FAILED');
  });

  it('face service error → 503', async () => {
    const s = await session({ requireFace: true });
    global.fetch = jest.fn().mockRejectedValue(new Error('down'));
    const res = await faceCheckIn('s3', s.id, s.code);
    expect(res.status).toBe(503);
  });
});

describe('Ringkasan presensi mahasiswa', () => {
  it('menampilkan sesi terbuka tanpa kode, riwayat, dan ringkasan', async () => {
    await sql('DELETE FROM attendance_sessions WHERE class_id = $1', [ids.class]);
    meeting = 0;
    const s1 = await session({ closed: true });
    const s2 = await session({ closed: true });
    await sql("INSERT INTO attendance_records (session_id, student_id, status, method) VALUES ($1, $2, 'hadir', 'code')", [s1.id, ids.s1]);
    const live = await session();
    void s2;

    const res = await request(app).get(`${API}/student/classes/${ids.class}/attendance`).set(auth(tokens.s1));
    expect(res.status).toBe(200);
    const { data } = res.body;
    expect(JSON.stringify(data)).not.toContain(live.code);
    expect(data.openSession).toMatchObject({ id: live.id, meetingNumber: 3, requireFace: false, recorded: null });
    expect(data.openSession.closesAt).toBeTruthy();
    expect(data.history.map((h) => [h.meetingNumber, h.status])).toEqual([[1, 'hadir'], [2, 'alpa']]);
    expect(data.summary).toMatchObject({ hadir: 1, izin: 0, sakit: 0, alpa: 1, percent: 50 });

    await checkIn('s1', live.id, live.code);
    const after = await request(app).get(`${API}/student/classes/${ids.class}/attendance`).set(auth(tokens.s1));
    expect(after.body.data.openSession.recorded).toBe('hadir');
  });

  it('bukan anggota → 404', async () => {
    const res = await request(app).get(`${API}/student/classes/${ids.class}/attendance`).set(auth(tokens.s5));
    expect(res.status).toBe(404);
  });
});
