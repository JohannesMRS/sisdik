/**
 * Fase 4B: log aktivitas pribadi (90 hari, berhalaman, allowlist, tanpa metadata mentah). Database uji, di-rollback.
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
const ids = {};
const tokens = {};
const sql = (text, params) => mockDb.client.query(text, params);
const activity = (who, qs = '') => request(app).get(`${API}/me/activity${qs}`).set(auth(tokens[who]));

async function audit(userId, action, ageMinutes, extra = {}) {
  await sql(
    `INSERT INTO audit_logs (user_id, action, entity_type, ip_address, metadata, created_at)
     VALUES ($1, $2, $3, $4, $5::jsonb, now() - make_interval(mins => $6))`,
    [userId, action, extra.entityType ?? null, extra.ip ?? '10.1.1.1', JSON.stringify(extra.metadata ?? { secret: 'x' }), ageMinutes],
  );
}

beforeAll(async () => {
  mockDb = await openTestTransaction();
  ids.a = await createUser(mockDb, { identifier: `AC${suffix}A`, role: 'student', fullName: 'Ani', studyProgramCode: 'TRPL', cohortYear: 2090 });
  ids.b = await createUser(mockDb, { identifier: `AC${suffix}B`, role: 'student', fullName: 'Budi', studyProgramCode: 'TRPL', cohortYear: 2090 });
  ids.p = await createUser(mockDb, { identifier: `AC${suffix}P`, role: 'lecturer', fullName: 'Dosen Paging' });
  tokens.a = await tokenFor(app, `AC${suffix}A`);
  tokens.b = await tokenFor(app, `AC${suffix}B`);
  tokens.p = await tokenFor(app, `AC${suffix}P`);
  // Abaikan audit login dari tokenFor di atas: hapus agar hitungan pasti.
  await sql('DELETE FROM audit_logs WHERE user_id = ANY($1)', [[ids.a, ids.b, ids.p]]);
  await audit(ids.a, 'LOGIN_SUCCESS', 91 * 24 * 60); // di luar 90 hari
  await audit(ids.a, 'ADMIN_USER_UPDATED', 30); // bukan allowlist
  await audit(ids.a, 'PASSWORD_CHANGED', 20, { metadata: { score: 0.99 } });
  await audit(ids.a, 'ATTENDANCE_CODE_FAILED', 15, { entityType: 'attendance_session', metadata: { attempts: 2 } });
  await audit(ids.a, 'LOGIN_SUCCESS', 10, { ip: '10.9.9.9' });
  await audit(ids.b, 'LOGIN_SUCCESS', 5);
  for (let i = 25; i >= 1; i -= 1) await audit(ids.p, 'GRADE_UPDATED', i);
});

afterAll(async () => {
  await mockDb.rollback();
});

describe('GET /me/activity', () => {
  test('hanya milik sendiri, allowlist, 90 hari, terbaru dulu, tanpa metadata', async () => {
    const res = await activity('a');
    expect(res.status).toBe(200);
    const { items, nextCursor } = res.body.data;
    expect(items.map((item) => item.action)).toEqual(['LOGIN_SUCCESS', 'ATTENDANCE_CODE_FAILED', 'PASSWORD_CHANGED']);
    expect(items[0]).toMatchObject({ label: 'Login berhasil', ipAddress: '10.9.9.9' });
    expect(typeof items[0].id).toBe('string');
    expect(items[0]).toHaveProperty('createdAt');
    expect(items[1]).toMatchObject({ label: 'Presensi', summary: 'Sesi presensi' });
    expect(items[2].label).toBe('Password diubah');
    for (const item of items) expect(item).not.toHaveProperty('metadata');
    expect(JSON.stringify(res.body)).not.toContain('0.99');
    expect(nextCursor).toBeNull();
  });

  test('berhalaman dengan cursor', async () => {
    const first = await activity('p', '?limit=20');
    expect(first.body.data.items).toHaveLength(20);
    expect(first.body.data.items[0].label).toBe('Nilai');
    expect(first.body.data.nextCursor).toEqual(expect.any(String));
    const second = await activity('p', `?limit=20&cursor=${first.body.data.nextCursor}`);
    expect(second.body.data.items).toHaveLength(5);
    expect(second.body.data.nextCursor).toBeNull();
    const all = [...first.body.data.items, ...second.body.data.items].map((item) => item.id);
    expect(new Set(all).size).toBe(25);
  });

  test('limit di luar 1–50 atau cursor bukan angka → 400', async () => {
    expect((await activity('a', '?limit=0')).status).toBe(400);
    expect((await activity('a', '?limit=51')).status).toBe(400);
    expect((await activity('a', '?cursor=abc')).status).toBe(400);
  });

  test('tanpa token → 401', async () => {
    expect((await request(app).get(`${API}/me/activity`)).status).toBe(401);
  });
});
