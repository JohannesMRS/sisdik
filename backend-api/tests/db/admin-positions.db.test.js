/**
 * Akun admin prodi dan jabatan dosen: hanya admin jurusan (database uji, di-rollback).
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
const id = (name) => `J${suffix}${name}`;
const ids = {};
const tokens = {};
const as = (who) => (req) => req.set(auth(tokens[who]));
const login = (identifier, password) => request(app).post(`${API}/auth/login`).send({ identifier, password });

beforeAll(async () => {
  mockDb = await openTestTransaction();
  // Kosongkan jabatan aktif yang mungkin ada di database uji agar test kaprodi deterministik.
  await mockDb.client.query('UPDATE lecturer_positions SET ends_on = current_date WHERE ends_on IS NULL');
  ids.dept = await createUser(mockDb, { identifier: id('AD'), role: 'admin', fullName: 'Admin Jurusan' });
  await createUser(mockDb, { identifier: id('AT'), role: 'admin', fullName: 'Admin TRPL', adminStudyProgramCode: 'TRPL' });
  ids.lecturerA = await createUser(mockDb, { identifier: id('L1'), role: 'lecturer', fullName: 'Dosen A' });
  ids.lecturerB = await createUser(mockDb, { identifier: id('L2'), role: 'lecturer', fullName: 'Dosen B' });
  for (const code of ['TRPL', 'MI']) {
    ids[code] = (await mockDb.client.query('SELECT id FROM study_programs WHERE code = $1', [code])).rows[0].id;
  }
  tokens.dept = await tokenFor(app, id('AD'));
  tokens.trpl = await tokenFor(app, id('AT'));
});
afterAll(async () => { if (mockDb) await mockDb.rollback(); });

describe('akun admin prodi', () => {
  it('admin prodi tidak bisa mengakses /admin/admins atau menunjuk jabatan → 403', async () => {
    expect((await as('trpl')(request(app).get(`${API}/admin/admins`))).status).toBe(403);
    expect((await as('trpl')(request(app).post(`${API}/admin/positions`).send({ lecturerId: ids.lecturerA, position: 'kajur' }))).status).toBe(403);
  });

  it('admin jurusan membuat admin prodi MI; login pertama wajib ganti password', async () => {
    const response = await as('dept')(request(app).post(`${API}/admin/admins`)
      .send({ identifier: id('MI'), fullName: 'Admin MI Baru', studyProgramId: ids.MI }));
    expect(response.status).toBe(201);
    expect(response.body.data).toMatchObject({ identifier: id('MI'), scope: 'study_program', studyProgram: { code: 'MI' }, isActive: true });
    ids.newAdmin = response.body.data.id;
    const loggedIn = await login(id('MI'), id('MI'));
    expect(loggedIn.status).toBe(200);
    expect(loggedIn.body.data.user).toMatchObject({ mustChangePassword: true, adminScope: { studyProgram: { code: 'MI' } } });
    tokens.newAdmin = loggedIn.body.data.token;
  });

  it('identifier dipakai → 409 IDENTIFIER_TAKEN', async () => {
    const response = await as('dept')(request(app).post(`${API}/admin/admins`)
      .send({ identifier: id('L1'), fullName: 'X', studyProgramId: ids.MI }));
    expect(response.status).toBe(409);
    expect(response.body.error.code).toBe('IDENTIFIER_TAKEN');
  });

  it('menonaktifkan admin prodi mencabut tokennya; menonaktifkan diri sendiri → 404', async () => {
    expect((await as('dept')(request(app).post(`${API}/admin/admins/${ids.newAdmin}/deactivate`))).status).toBe(200);
    expect((await request(app).get(`${API}/me`).set(auth(tokens.newAdmin))).status).toBe(401);
    expect((await as('dept')(request(app).post(`${API}/admin/admins/${ids.dept}/deactivate`))).status).toBe(404);
  });

  it('daftar admin memuat admin prodi', async () => {
    const response = await as('dept')(request(app).get(`${API}/admin/admins`));
    expect(response.body.data.find((row) => row.id === ids.newAdmin)).toMatchObject({ isActive: false, studyProgram: { code: 'MI' } });
  });
});

describe('jabatan dosen', () => {
  it('kaprodi TRPL hanya satu; boleh menunjuk lagi setelah diakhiri', async () => {
    const first = await as('dept')(request(app).post(`${API}/admin/positions`)
      .send({ lecturerId: ids.lecturerA, position: 'kaprodi', studyProgramId: ids.TRPL }));
    expect(first.status).toBe(201);
    expect(first.body.data).toMatchObject({ position: 'kaprodi', lecturer: { id: ids.lecturerA }, studyProgram: { code: 'TRPL' }, endsOn: null });
    const second = await as('dept')(request(app).post(`${API}/admin/positions`)
      .send({ lecturerId: ids.lecturerB, position: 'kaprodi', studyProgramId: ids.TRPL }));
    expect(second.status).toBe(409);
    expect(second.body.error.code).toBe('POSITION_OCCUPIED');
    expect((await as('dept')(request(app).post(`${API}/admin/positions/${first.body.data.id}/end`).send({}))).status).toBe(200);
    const again = await as('dept')(request(app).post(`${API}/admin/positions/${first.body.data.id}/end`).send({}));
    expect(again.status).toBe(409);
    expect(again.body.error.code).toBe('POSITION_ENDED');
    const replaced = await as('dept')(request(app).post(`${API}/admin/positions`)
      .send({ lecturerId: ids.lecturerB, position: 'kaprodi', studyProgramId: ids.TRPL }));
    expect(replaced.status).toBe(201);
  });

  it('kaprodi tanpa prodi → 400 di field studyProgramId', async () => {
    const response = await as('dept')(request(app).post(`${API}/admin/positions`).send({ lecturerId: ids.lecturerA, position: 'kalab' }));
    expect(response.status).toBe(400);
    expect(response.body.error.details[0].field).toBe('studyProgramId');
  });

  it('kajur memakai jurusan; detail dosen memuat jabatan aktif; admin prodi bisa membaca daftar jabatan', async () => {
    const kajur = await as('dept')(request(app).post(`${API}/admin/positions`).send({ lecturerId: ids.lecturerA, position: 'kajur' }));
    expect(kajur.status).toBe(201);
    expect(kajur.body.data.department).toMatchObject({ code: 'KI' });
    const lecturer = await as('dept')(request(app).get(`${API}/admin/lecturers/${ids.lecturerA}`));
    expect(lecturer.body.data.positions).toEqual([expect.objectContaining({ position: 'kajur', scopeName: 'Teknik Komputer dan Informatika' })]);
    const list = await as('trpl')(request(app).get(`${API}/admin/positions`));
    expect(list.status).toBe(200);
    expect(list.body.data.map((row) => row.position)).toEqual(expect.arrayContaining(['kajur', 'kaprodi']));
  });
});
