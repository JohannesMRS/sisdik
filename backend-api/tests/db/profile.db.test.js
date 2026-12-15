/**
 * Fase 4B: profil diperluas — edit profil sendiri, field admin, profil pengguna lain dengan kontak terbatas per hubungan.
 * Database uji, di-rollback.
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
  API, createUser, createPeriod, createClassGroup, createClass, tokenFor, auth,
} = require('../helpers/api-fixtures');

const suffix = Date.now().toString().slice(-6);
const id = (name) => `PF${suffix}${name}`;
const ids = {};
const tokens = {};
const sql = (text, params) => mockDb.client.query(text, params);
const as = (who, req) => req.set(auth(tokens[who]));
const profileOf = (who, target) => as(who, request(app).get(`${API}/users/${ids[target]}/profile`));

async function course(code) {
  return (await sql(
    `INSERT INTO courses (code, name, credits, semester, study_program_id)
     VALUES ($1, $2, 3, 3, (SELECT id FROM study_programs WHERE code = 'TRPL')) RETURNING id`, [id(code), `MK ${code}`],
  )).rows[0].id;
}

beforeAll(async () => {
  mockDb = await openTestTransaction();
  ids.past = await createPeriod(mockDb, { startYear: 2011, term: 'ganjil' });
  ids.period = await createPeriod(mockDb, { startYear: 2091, term: 'ganjil', active: true });
  ids.lTeach = await createUser(mockDb, { identifier: id('LT'), role: 'lecturer', fullName: 'Dosen Pengampu' });
  ids.lOld = await createUser(mockDb, { identifier: id('LO'), role: 'lecturer', fullName: 'Dosen Lama' });
  ids.lAdv = await createUser(mockDb, { identifier: id('LW'), role: 'lecturer', fullName: 'Dosen Wali' });
  ids.lNone = await createUser(mockDb, { identifier: id('LN'), role: 'lecturer', fullName: 'Dosen Lain' });
  ids.group = await createClassGroup(mockDb, { studyProgramCode: 'TRPL', cohortYear: 2090, section: 'A', advisorId: ids.lAdv });
  ids.s1 = await createUser(mockDb, {
    identifier: id('S1'), role: 'student', fullName: 'Ani', studyProgramCode: 'TRPL', cohortYear: 2090, classGroupId: ids.group,
  });
  ids.s2 = await createUser(mockDb, { identifier: id('S2'), role: 'student', fullName: 'Budi', studyProgramCode: 'TRPL', cohortYear: 2090 });
  ids.sMi = await createUser(mockDb, { identifier: id('SM'), role: 'student', fullName: 'Cici', studyProgramCode: 'MI', cohortYear: 2090 });
  ids.sOff = await createUser(mockDb, { identifier: id('SX'), role: 'student', fullName: 'Nonaktif', studyProgramCode: 'TRPL', cohortYear: 2090 });
  await sql('UPDATE users SET is_active = false WHERE id = $1', [ids.sOff]);
  ids.dept = await createUser(mockDb, { identifier: id('AJ'), role: 'admin', fullName: 'Admin Jurusan' });
  ids.trpl = await createUser(mockDb, { identifier: id('AT'), role: 'admin', fullName: 'Admin TRPL', adminStudyProgramCode: 'TRPL' });
  await createClass(mockDb, {
    courseId: await course('A'), classGroupId: ids.group, periodId: ids.period, lecturerIds: [ids.lTeach], coordinatorId: ids.lTeach, studentIds: [ids.s1],
  });
  await createClass(mockDb, {
    courseId: await course('B'), classGroupId: ids.group, periodId: ids.past, lecturerIds: [ids.lOld], coordinatorId: ids.lOld, studentIds: [ids.s1],
  });
  await sql(
    "UPDATE students SET email = 'ani@mail.com', phone = '6281111111111', bio = 'Suka Flutter', gender = 'P' WHERE user_id = $1", [ids.s1],
  );
  await sql(
    `UPDATE lecturers SET email = 'dosen@polmed.ac.id', phone = '6282222222222', gender = 'L',
            academic_title_prefix = 'Dr.', academic_title_suffix = 'S.Kom., M.Kom.' WHERE user_id = $1`, [ids.lTeach],
  );
  for (const who of ['s1', 's2', 'lTeach', 'lOld', 'lAdv', 'lNone', 'dept', 'trpl']) {
    const codes = { s1: 'S1', s2: 'S2', lTeach: 'LT', lOld: 'LO', lAdv: 'LW', lNone: 'LN', dept: 'AJ', trpl: 'AT' };
    tokens[who] = await tokenFor(app, id(codes[who]));
  }
});

afterAll(async () => {
  await mockDb.rollback();
});

describe('PATCH /me/profile', () => {
  test('mahasiswa mengubah kontak & bio sendiri, /me ikut berubah, audit tanpa nilai', async () => {
    const res = await as('s2', request(app).patch(`${API}/me/profile`))
      .send({ email: 'Budi@Mail.COM', phone: '0812-3456-7890', bio: 'Halo' });
    expect(res.status).toBe(200);
    expect(res.body.data).toEqual({ bio: 'Halo', email: 'budi@mail.com', phone: '6281234567890' });

    const me = await as('s2', request(app).get(`${API}/me`));
    expect(me.body.data).toMatchObject({ email: 'budi@mail.com', phone: '6281234567890', bio: 'Halo', gender: null });

    const audit = await sql(
      "SELECT metadata FROM audit_logs WHERE user_id = $1 AND action = 'PROFILE_UPDATED' ORDER BY id DESC LIMIT 1", [ids.s2],
    );
    expect(audit.rows[0].metadata).toEqual({ fields: ['bio', 'email', 'phone'] });
    expect(JSON.stringify(audit.rows[0].metadata)).not.toContain('budi@mail.com');
  });

  test('string kosong menghapus kontak', async () => {
    const res = await as('s2', request(app).patch(`${API}/me/profile`)).send({ phone: '' });
    expect(res.status).toBe(200);
    expect(res.body.data.phone).toBeNull();
    expect(res.body.data.email).toBe('budi@mail.com');
  });

  test('dosen & admin juga bisa', async () => {
    expect((await as('lNone', request(app).patch(`${API}/me/profile`)).send({ bio: 'Dosen jaringan' })).status).toBe(200);
    expect((await as('dept', request(app).patch(`${API}/me/profile`)).send({ email: 'admin@polmed.ac.id' })).status).toBe(200);
  });

  test('field resmi (gender) tidak boleh diubah sendiri → 400', async () => {
    const res = await as('s2', request(app).patch(`${API}/me/profile`)).send({ gender: 'L' });
    expect(res.status).toBe(400);
  });

  test('tanpa token → 401', async () => {
    expect((await request(app).patch(`${API}/me/profile`).send({ bio: 'x' })).status).toBe(401);
  });
});

describe('GET /me', () => {
  test('dosen mendapat gelar & jenis kelamin', async () => {
    const res = await as('lTeach', request(app).get(`${API}/me`));
    expect(res.body.data).toMatchObject({
      gender: 'L', academicTitlePrefix: 'Dr.', academicTitleSuffix: 'S.Kom., M.Kom.', email: 'dosen@polmed.ac.id',
    });
  });
});

describe('GET /users/:id/profile', () => {
  test('profil publik dosen terlihat siapa pun, dengan gelar', async () => {
    const res = await profileOf('s2', 'lTeach');
    expect(res.status).toBe(200);
    expect(res.body.data).toMatchObject({
      id: ids.lTeach, role: 'lecturer', fullName: 'Dosen Pengampu', academicTitlePrefix: 'Dr.', gender: 'L',
    });
    expect(res.body.data).not.toHaveProperty('email');
    expect(res.body.data).not.toHaveProperty('phone');
  });

  test('pemilik melihat kontak sendiri', async () => {
    const res = await profileOf('s1', 's1');
    expect(res.body.data).toMatchObject({ email: 'ani@mail.com', phone: '6281111111111', bio: 'Suka Flutter' });
  });

  test('mahasiswa → mahasiswa lain: tanpa kontak', async () => {
    const res = await profileOf('s2', 's1');
    expect(res.status).toBe(200);
    expect(res.body.data.bio).toBe('Suka Flutter');
    expect(res.body.data).not.toHaveProperty('email');
    expect(res.body.data).not.toHaveProperty('phone');
  });

  test('dosen pengampu (periode aktif) ↔ mahasiswa: kontak terlihat dua arah', async () => {
    expect((await profileOf('lTeach', 's1')).body.data.email).toBe('ani@mail.com');
    expect((await profileOf('s1', 'lTeach')).body.data.phone).toBe('6282222222222');
  });

  test('dosen pengampu periode nonaktif: tanpa kontak', async () => {
    expect((await profileOf('lOld', 's1')).body.data).not.toHaveProperty('email');
  });

  test('dosen wali rombel: kontak terlihat', async () => {
    expect((await profileOf('lAdv', 's1')).body.data.phone).toBe('6281111111111');
  });

  test('dosen ↔ dosen dan dosen tanpa hubungan: tanpa kontak', async () => {
    expect((await profileOf('lNone', 'lTeach')).body.data).not.toHaveProperty('email');
    expect((await profileOf('lNone', 's1')).body.data).not.toHaveProperty('email');
  });

  test('admin prodi: kontak mahasiswa prodinya saja; admin jurusan: semua', async () => {
    expect((await profileOf('trpl', 's1')).body.data.email).toBe('ani@mail.com');
    expect((await profileOf('trpl', 'sMi')).body.data).not.toHaveProperty('email');
    expect((await profileOf('dept', 'sMi')).body.data).toHaveProperty('email', null);
    expect((await profileOf('dept', 'lTeach')).body.data.email).toBe('dosen@polmed.ac.id');
  });

  test('akun nonaktif, tidak ada, atau id bukan UUID → 404', async () => {
    expect((await profileOf('s1', 'sOff')).status).toBe(404);
    expect((await as('s1', request(app).get(`${API}/users/00000000-0000-4000-8000-000000000000/profile`))).status).toBe(404);
    expect((await as('s1', request(app).get(`${API}/users/abc/profile`))).status).toBe(404);
  });
});

describe('field profil oleh admin', () => {
  test('admin jurusan mengisi gelar & jenis kelamin dosen', async () => {
    const res = await as('dept', request(app).put(`${API}/admin/lecturers/${ids.lNone}`))
      .send({ gender: 'P', academicTitlePrefix: '', academicTitleSuffix: 'S.T., M.T.', phone: '081299998888' });
    expect(res.status).toBe(200);
    expect(res.body.data).toMatchObject({
      gender: 'P', academicTitlePrefix: null, academicTitleSuffix: 'S.T., M.T.', phone: '6281299998888',
    });
  });

  test('admin prodi mengoreksi email & jenis kelamin mahasiswa prodinya', async () => {
    const res = await as('trpl', request(app).put(`${API}/admin/students/${ids.s2}`))
      .send({ email: 'budi.baru@mail.com', gender: 'L' });
    expect(res.status).toBe(200);
    expect(res.body.data).toMatchObject({ email: 'budi.baru@mail.com', gender: 'L', name: 'Budi' });
  });

  test('admin prodi tidak bisa ke mahasiswa prodi lain', async () => {
    expect((await as('trpl', request(app).put(`${API}/admin/students/${ids.sMi}`)).send({ gender: 'L' })).status).toBe(404);
  });

  test('WA tidak valid → 400', async () => {
    expect((await as('dept', request(app).put(`${API}/admin/students/${ids.s2}`)).send({ phone: '123' })).status).toBe(400);
  });
});
