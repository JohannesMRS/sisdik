/**
 * Fase 4B: peringatan keamanan admin (login gagal berulang, akun nonaktif, kode presensi terkunci). Database uji, di-rollback.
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
const { API, createUser, tokenFor, auth } = require('../helpers/api-fixtures');

const suffix = Date.now().toString().slice(-6);
const nim = (name) => `SA${suffix}${name}`;
const ids = {};
const tokens = {};
const sql = (text, params) => mockDb.client.query(text, params);
const alerts = (who, qs = '') => request(app).get(`${API}/admin/security-alerts${qs}`).set(auth(tokens[who]));
const IP_BURST = `198.51.${Number(suffix) % 250}.7`;

async function failed(identifier, minutesAgo, ip = '10.2.2.2', reason = 'password') {
  await sql(
    `INSERT INTO audit_logs (action, ip_address, metadata, created_at)
     VALUES ('LOGIN_FAILED', $1, $2::jsonb, now() - make_interval(mins => $3))`,
    [ip, JSON.stringify({ identifier, reason }), minutesAgo],
  );
}

const mine = (items) => items.filter((item) => (item.user && item.user.identifier.startsWith(`SA${suffix}`)) || item.ipAddress === IP_BURST);

beforeAll(async () => {
  mockDb = await openTestTransaction();
  ids.trplStudent = await createUser(mockDb, { identifier: nim('T1'), role: 'student', fullName: 'Ani TRPL', studyProgramCode: 'TRPL', cohortYear: 2090 });
  ids.four = await createUser(mockDb, { identifier: nim('T4'), role: 'student', fullName: 'Empat Kali', studyProgramCode: 'TRPL', cohortYear: 2090 });
  ids.spread = await createUser(mockDb, { identifier: nim('T5'), role: 'student', fullName: 'Jarang', studyProgramCode: 'TRPL', cohortYear: 2090 });
  ids.old = await createUser(mockDb, { identifier: nim('T8'), role: 'student', fullName: 'Lama', studyProgramCode: 'TRPL', cohortYear: 2090 });
  ids.off = await createUser(mockDb, { identifier: nim('OFF'), role: 'student', fullName: 'Nonaktif', studyProgramCode: 'TRPL', cohortYear: 2090 });
  ids.lock = await createUser(mockDb, { identifier: nim('LK'), role: 'student', fullName: 'Terkunci', studyProgramCode: 'TRPL', cohortYear: 2090 });
  await createUser(mockDb, { identifier: nim('AJ'), role: 'admin', fullName: 'Admin Jurusan' });
  await createUser(mockDb, { identifier: nim('AT'), role: 'admin', fullName: 'Admin TRPL', adminStudyProgramCode: 'TRPL' });
  await createUser(mockDb, { identifier: nim('AM'), role: 'admin', fullName: 'Admin MI', adminStudyProgramCode: 'MI' });
  tokens.dept = await tokenFor(app, nim('AJ'));
  tokens.trpl = await tokenFor(app, nim('AT'));
  tokens.mi = await tokenFor(app, nim('AM'));
  tokens.student = await tokenFor(app, nim('T1'));
  await sql('UPDATE users SET is_active = false WHERE id = $1', [ids.off]);

  for (let i = 0; i < 5; i += 1) await failed(nim('T1'), 60 - i * 2); // 5× dalam 8 menit
  for (let i = 0; i < 4; i += 1) await failed(nim('T4'), 60 - i); // 4× saja
  for (let i = 0; i < 5; i += 1) await failed(nim('T5'), 200 - i * 20); // 5× tetapi berjarak 20 menit
  for (let i = 0; i < 5; i += 1) await failed(nim('T8'), 8 * 24 * 60 + i); // 8 hari lalu
  for (let i = 0; i < 5; i += 1) await failed(`TIDAKADA${suffix}${i}`, 30 - i, IP_BURST); // IP sama, akun tak dikenal
  await sql(
    `INSERT INTO audit_logs (user_id, action, entity_type, ip_address, metadata, created_at)
     VALUES ($1, 'ATTENDANCE_CODE_FAILED', 'attendance_session', '10.3.3.3', '{"attempts": 4}', now() - interval '11 minutes'),
            ($1, 'ATTENDANCE_CODE_FAILED', 'attendance_session', '10.3.3.3', '{"attempts": 5}', now() - interval '10 minutes')`,
    [ids.lock],
  );
});

afterAll(async () => {
  await mockDb.rollback();
});

describe('LOGIN_FAILED mencatat alasan', () => {
  test('login ke akun nonaktif: respons tetap generik, audit reason inactive', async () => {
    const res = await request(app).post(`${API}/auth/login`).send({ identifier: nim('OFF'), password: 'Rahasia123' });
    expect(res.status).toBe(401);
    expect(res.body.error?.code ?? res.body.code).toBe('INVALID_CREDENTIALS');
    const row = await sql(
      "SELECT metadata FROM audit_logs WHERE action = 'LOGIN_FAILED' AND metadata->>'identifier' = $1", [nim('OFF')],
    );
    expect(row.rows[0].metadata).toEqual({ identifier: nim('OFF'), reason: 'inactive' });
  });

  test('password salah pada akun aktif → reason password', async () => {
    await request(app).post(`${API}/auth/login`).send({ identifier: nim('T4'), password: 'SalahSekali1' });
    const row = await sql(
      "SELECT metadata FROM audit_logs WHERE action = 'LOGIN_FAILED' AND metadata->>'identifier' = $1 ORDER BY id DESC LIMIT 1", [nim('T4')],
    );
    expect(row.rows[0].metadata.reason).toBe('password');
  });
});

describe('GET /admin/security-alerts', () => {
  test('admin jurusan melihat semua jenis peringatan', async () => {
    const res = await alerts('dept');
    expect(res.status).toBe(200);
    const items = mine(res.body.data.items);
    const byType = (type) => items.filter((item) => item.type === type);

    const account = byType('LOGIN_BURST_ACCOUNT');
    // T4: 4× seed (60 menit lalu) + 1× dari test login (sekarang) → beda jendela 15 menit, tidak memicu.
    expect(account.map((item) => item.user.identifier)).toEqual([nim('T1')]);
    expect(account[0]).toMatchObject({
      label: 'Login gagal berulang pada akun', count: 5, ipAddress: null,
      user: { id: ids.trplStudent, fullName: 'Ani TRPL', studyProgram: { code: 'TRPL' } },
    });
    expect(account[0]).toHaveProperty('firstAt');
    expect(account[0]).toHaveProperty('lastAt');

    const ip = byType('LOGIN_BURST_IP');
    expect(ip).toHaveLength(1);
    expect(ip[0]).toMatchObject({ ipAddress: IP_BURST, count: 5, user: null, label: 'Login gagal berulang dari satu IP' });

    const inactive = byType('INACTIVE_LOGIN');
    expect(inactive.map((item) => item.user.id)).toEqual([ids.off]);

    const lockout = byType('ATTENDANCE_LOCKOUT');
    expect(lockout).toHaveLength(1);
    expect(lockout[0]).toMatchObject({ user: { id: ids.lock }, count: 1, label: 'Kode presensi salah sampai terkunci' });

    // Terbaru di atas.
    const lastAts = res.body.data.items.map((item) => new Date(item.lastAt).getTime());
    expect([...lastAts].sort((x, y) => y - x)).toEqual(lastAts);
  });

  test('admin prodi TRPL: akun prodinya saja, tanpa peringatan IP', async () => {
    const items = mine((await alerts('trpl')).body.data.items);
    expect(items.some((item) => item.type === 'LOGIN_BURST_IP')).toBe(false);
    expect(items.some((item) => item.type === 'LOGIN_BURST_ACCOUNT' && item.user.id === ids.trplStudent)).toBe(true);
  });

  test('admin prodi MI tidak melihat akun TRPL', async () => {
    expect(mine((await alerts('mi')).body.data.items)).toEqual([]);
  });

  test('rentang hari: 30 hari memuat kejadian 8 hari lalu', async () => {
    const items = mine((await alerts('dept', '?days=30')).body.data.items);
    expect(items.some((item) => item.user?.id === ids.old)).toBe(true);
  });

  test('days di luar 1–30 → 400; mahasiswa → 403', async () => {
    expect((await alerts('dept', '?days=31')).status).toBe(400);
    expect((await alerts('dept', '?days=0')).status).toBe(400);
    expect((await alerts('student')).status).toBe(403);
  });
});
