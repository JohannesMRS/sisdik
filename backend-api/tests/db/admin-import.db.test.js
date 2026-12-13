/**
 * Import mahasiswa CSV: pratinjau, simpan semua-atau-tidak, dan cakupan prodi (database uji, di-rollback).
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
const id = (name) => `I${suffix}${name}`;
const tokens = {};
const ids = {};
const as = (who) => (req) => req.set(auth(tokens[who]));
const COHORT = 2086;

const csv = (rows) => Buffer.from(['nim,nama,angkatan,rombel', ...rows].join('\n'));
const upload = (who, file, fields = {}) => {
  let req = as(who)(request(app).post(`${API}/admin/students/import`));
  for (const [key, value] of Object.entries(fields)) req = req.field(key, value);
  return req.attach('file', file, 'mahasiswa.csv');
};
const countNew = async () => Number((await mockDb.client.query('SELECT COUNT(*) FROM users WHERE identifier LIKE $1', [`I${suffix}%N%`])).rows[0].count);

beforeAll(async () => {
  mockDb = await openTestTransaction();
  await createUser(mockDb, { identifier: id('AD'), role: 'admin', fullName: 'Admin Jurusan' });
  await createUser(mockDb, { identifier: id('AT'), role: 'admin', fullName: 'Admin TRPL', adminStudyProgramCode: 'TRPL' });
  await createUser(mockDb, { identifier: id('AM'), role: 'admin', fullName: 'Admin MI', adminStudyProgramCode: 'MI' });
  await createUser(mockDb, { identifier: id('N9'), role: 'student', fullName: 'Sudah Ada', studyProgramCode: 'TRPL' });
  ids.trpl = (await mockDb.client.query("SELECT id FROM study_programs WHERE code = 'TRPL'")).rows[0].id;
  tokens.dept = await tokenFor(app, id('AD'));
  tokens.trpl = await tokenFor(app, id('AT'));
  tokens.mi = await tokenFor(app, id('AM'));
});
afterAll(async () => { if (mockDb) await mockDb.rollback(); });

const rows = [`${id('N1')},Ani,${COHORT},A`, `${id('N2')},Budi,${COHORT},A`, `${id('N3')},Caca,${COHORT},B`];

it('pratinjau (dryRun default) tidak menyimpan apa pun', async () => {
  const response = await upload('trpl', csv(rows));
  expect(response.status).toBe(200);
  expect(response.body.data).toMatchObject({ total: 3, created: 0, classGroupsCreated: [`TRPL ${COHORT}-A`, `TRPL ${COHORT}-B`], errors: [] });
  expect(await countNew()).toBe(1);
});

it('satu NIM sudah ada → 400 IMPORT_INVALID dan tidak ada yang tersimpan', async () => {
  const response = await upload('trpl', csv([...rows, `${id('N9')},Dobel,${COHORT},A`]), { dryRun: 'false' });
  expect(response.status).toBe(400);
  expect(response.body.error.code).toBe('IMPORT_INVALID');
  expect(response.body.error.details).toEqual([expect.objectContaining({ line: 5, field: 'nim' })]);
  expect(await countNew()).toBe(1);
});

it('admin MI mengirim prodi TRPL → 404; admin jurusan tanpa prodi → 400', async () => {
  expect((await upload('mi', csv(rows), { studyProgramId: ids.trpl })).status).toBe(404);
  const dept = await upload('dept', csv(rows));
  expect(dept.status).toBe(400);
  expect(dept.body.error.details[0].field).toBe('studyProgramId');
});

it('simpan membuat mahasiswa, rombel, dan audit; login pertama memakai NIM', async () => {
  const response = await upload('trpl', csv(rows), { dryRun: 'false' });
  expect(response.status).toBe(200);
  expect(response.body.data).toMatchObject({ total: 3, created: 3 });
  const stored = await mockDb.client.query(
    `SELECT s.cohort_year, cg.section, sp.code, u.must_change_password FROM users u JOIN students s ON s.user_id = u.id
     JOIN study_programs sp ON sp.id = s.study_program_id JOIN class_groups cg ON cg.id = s.class_group_id
     WHERE u.identifier = $1`,
    [id('N3')],
  );
  expect(stored.rows[0]).toEqual({ cohort_year: COHORT, section: 'B', code: 'TRPL', must_change_password: true });
  const login = await request(app).post(`${API}/auth/login`).send({ identifier: id('N1'), password: id('N1') });
  expect(login.status).toBe(200);
  const audit = await mockDb.client.query("SELECT metadata FROM audit_logs WHERE action = 'ADMIN_STUDENTS_IMPORTED' ORDER BY id DESC LIMIT 1");
  expect(audit.rows[0].metadata).toEqual({ studyProgramId: ids.trpl, count: 3 });
});

it('file bukan CSV yang valid → 400 IMPORT_INVALID', async () => {
  const response = await upload('trpl', Buffer.from('bukan,csv\n'));
  expect(response.status).toBe(400);
  expect(response.body.error.code).toBe('IMPORT_INVALID');
});

it('file > 1 MB → 413 FILE_TOO_LARGE', async () => {
  const response = await upload('trpl', Buffer.alloc(1024 * 1024 + 10, 'a'));
  expect(response.status).toBe(413);
  expect(response.body.error.code).toBe('FILE_TOO_LARGE');
});
