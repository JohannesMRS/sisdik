/**
 * Fase 4A: pengumuman bersasaran — siapa melihat apa, siapa boleh menulis/mengubah/menghapus. Database uji, di-rollback.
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
  API, createUser, createPeriod, createClassGroup, createClass, createAnnouncement, tokenFor, auth,
} = require('../helpers/api-fixtures');

const suffix = Date.now().toString().slice(-6);
const id = (name) => `PG${suffix}${name}`;
const ids = {};
const tokens = {};
const sql = (text, params) => mockDb.client.query(text, params);
const as = (who, req) => req.set(auth(tokens[who]));
const A = `${API}/announcements`;
const titles = (res) => res.body.data.items.map((item) => item.title);

async function course(code, programCode = 'TRPL') {
  return (await sql(
    `INSERT INTO courses (code, name, credits, semester, study_program_id)
     VALUES ($1, $2, 3, 3, (SELECT id FROM study_programs WHERE code = $3)) RETURNING id`, [id(code), `MK ${code}`, programCode],
  )).rows[0].id;
}

beforeAll(async () => {
  mockDb = await openTestTransaction();
  // Pengumuman demo/lain di DB uji tidak boleh mengganggu: test hanya melihat judul berawalan prefix.
  ids.period = await createPeriod(mockDb, { startYear: 2091, term: 'ganjil', active: true });
  ids.gA = await createClassGroup(mockDb, { studyProgramCode: 'TRPL', cohortYear: 2090, section: 'A' });
  ids.gB = await createClassGroup(mockDb, { studyProgramCode: 'TRPL', cohortYear: 2090, section: 'B' });
  ids.gOld = await createClassGroup(mockDb, { studyProgramCode: 'TRPL', cohortYear: 2089, section: 'A' });
  ids.gMi = await createClassGroup(mockDb, { studyProgramCode: 'MI', cohortYear: 2090, section: 'A' });
  ids.l1 = await createUser(mockDb, { identifier: id('L1'), role: 'lecturer', fullName: 'Dosen Satu' });
  ids.l2 = await createUser(mockDb, { identifier: id('L2'), role: 'lecturer', fullName: 'Dosen Dua' });
  ids.s1 = await createUser(mockDb, { identifier: id('S1'), role: 'student', fullName: 'Ani', studyProgramCode: 'TRPL', cohortYear: 2090, classGroupId: ids.gA });
  ids.dept = await createUser(mockDb, { identifier: id('AJ'), role: 'admin', fullName: 'Admin Jurusan' });
  ids.trpl = await createUser(mockDb, { identifier: id('AT'), role: 'admin', fullName: 'Admin TRPL', adminStudyProgramCode: 'TRPL' });
  ids.mi = await createUser(mockDb, { identifier: id('AM'), role: 'admin', fullName: 'Admin MI', adminStudyProgramCode: 'MI' });
  ids.cA = await createClass(mockDb, { courseId: await course('A'), classGroupId: ids.gA, periodId: ids.period, lecturerIds: [ids.l1], coordinatorId: ids.l1, studentIds: [ids.s1] });
  ids.cB = await createClass(mockDb, { courseId: await course('B'), classGroupId: ids.gB, periodId: ids.period, lecturerIds: [ids.l2], coordinatorId: ids.l2 });
  ids.cGone = await createClass(mockDb, { courseId: await course('G'), classGroupId: ids.gA, periodId: ids.period, lecturerIds: [ids.l2], coordinatorId: ids.l2, studentIds: [ids.s1] });
  await sql('UPDATE class_members SET removed_at = now() WHERE class_id = $1', [ids.cGone]);

  const make = (title, fields) => createAnnouncement(mockDb, { title: `${id('')} ${title}`, ...fields });
  const t = (minutes) => new Date(Date.now() - minutes * 60000).toISOString();
  await make('jurusan semua', { authorId: ids.dept, scope: 'department', createdAt: t(90) });
  await make('jurusan mahasiswa', { authorId: ids.dept, scope: 'department', audience: 'students', createdAt: t(80) });
  await make('jurusan dosen', { authorId: ids.dept, scope: 'department', audience: 'lecturers', createdAt: t(70) });
  await make('trpl semua', { authorId: ids.trpl, scope: 'study_program', studyProgramCode: 'TRPL', createdAt: t(60) });
  await make('trpl angkatan', { authorId: ids.trpl, scope: 'study_program', studyProgramCode: 'TRPL', cohortYear: 2090, createdAt: t(50) });
  await make('trpl angkatan lama', { authorId: ids.trpl, scope: 'study_program', studyProgramCode: 'TRPL', cohortYear: 2089, createdAt: t(49) });
  await make('trpl rombel A', { authorId: ids.trpl, scope: 'study_program', studyProgramCode: 'TRPL', classGroupId: ids.gA, createdAt: t(40) });
  await make('trpl rombel B', { authorId: ids.trpl, scope: 'study_program', studyProgramCode: 'TRPL', classGroupId: ids.gB, createdAt: t(39) });
  await make('mi semua', { authorId: ids.mi, scope: 'study_program', studyProgramCode: 'MI', createdAt: t(30) });
  await make('kelas A', { authorId: ids.l1, scope: 'class', classId: ids.cA, createdAt: t(20) });
  await make('kelas keluar', { authorId: ids.l2, scope: 'class', classId: ids.cGone, createdAt: t(19) });
  await make('kedaluwarsa', { authorId: ids.dept, scope: 'department', expiresAt: t(1), createdAt: t(10) });
  await make('disematkan', { authorId: ids.dept, scope: 'department', pinned: true, createdAt: t(100) });

  for (const [who, nid] of [['l1', 'L1'], ['l2', 'L2'], ['s1', 'S1'], ['dept', 'AJ'], ['trpl', 'AT'], ['mi', 'AM']]) {
    tokens[who] = await tokenFor(app, id(nid));
  }
});

afterAll(async () => {
  await mockDb.rollback();
});

// Ambil semua halaman lalu saring judul milik suite ini.
async function visible(who, path = A) {
  const all = [];
  for (let page = 1; page < 20; page += 1) {
    const res = await as(who, request(app).get(`${path}?page=${page}`));
    expect(res.status).toBe(200);
    all.push(...res.body.data.items);
    if (!res.body.data.hasMore) break;
  }
  return all.filter((item) => item.title.startsWith(id(''))).map((item) => item.title.slice(id('').length + 1));
}

describe('Visibilitas', () => {
  test('mahasiswa TRPL 2090-A melihat sasarannya saja, disematkan di atas', async () => {
    expect(await visible('s1')).toEqual([
      'disematkan', 'kelas A', 'trpl rombel A', 'trpl angkatan', 'trpl semua', 'jurusan mahasiswa', 'jurusan semua',
    ]);
  });

  test('dosen melihat jurusan (semua/dosen), prodi dari kelas ampuannya, dan kelas ampuannya', async () => {
    const seen = await visible('l1');
    expect(seen).toEqual(expect.arrayContaining(['disematkan', 'kelas A', 'trpl semua', 'jurusan dosen', 'jurusan semua']));
    expect(seen).not.toEqual(expect.arrayContaining(['jurusan mahasiswa']));
    expect(seen).not.toContain('mi semua');
    expect(seen).not.toContain('kelas keluar');
  });

  test('admin prodi MI tidak melihat pengumuman prodi TRPL', async () => {
    const seen = await visible('mi');
    expect(seen).toContain('mi semua');
    expect(seen).toContain('jurusan semua');
    expect(seen).not.toContain('trpl semua');
  });

  test('item membawa label sasaran dan nama pembuat; halaman 20 dengan hasMore', async () => {
    const res = await as('s1', request(app).get(`${A}?page=1`));
    const item = res.body.data.items.find((entry) => entry.title === `${id('')} trpl angkatan`);
    expect(item).toMatchObject({ scope: 'study_program', targetLabel: 'TRPL · Angkatan 2090', authorName: 'Admin TRPL', pinned: false });
    expect(res.body.data.items.length).toBeLessThanOrEqual(20);
    expect(res.body.data.page).toBe(1);
  });

  test('pengumuman kelas: anggota aktif dan pengampu boleh, mahasiswa yang dikeluarkan 404', async () => {
    const student = await as('s1', request(app).get(`${API}/classes/${ids.cA}/announcements`));
    expect(student.status).toBe(200);
    expect(student.body.data.map((item) => item.title)).toEqual([`${id('')} kelas A`]);
    expect((await as('l1', request(app).get(`${API}/classes/${ids.cA}/announcements`))).status).toBe(200);
    expect((await as('s1', request(app).get(`${API}/classes/${ids.cGone}/announcements`))).status).toBe(404);
    expect((await as('l2', request(app).get(`${API}/classes/${ids.cA}/announcements`))).status).toBe(404);
  });

  test('/announcements/mine memuat milik sendiri termasuk yang kedaluwarsa', async () => {
    const seen = await visible('dept', `${A}/mine`);
    expect(seen).toEqual(expect.arrayContaining(['kedaluwarsa', 'disematkan', 'jurusan dosen']));
    expect(seen).not.toContain('trpl semua');
  });
});

describe('Menulis', () => {
  const post = (who, body) => as(who, request(app).post(A)).send({ title: `${id('')} baru`, body: 'Isi.', ...body });
  const trplId = async () => (await sql("SELECT id FROM study_programs WHERE code = 'TRPL'")).rows[0].id;

  test('admin jurusan menulis untuk jurusan; audit tanpa isi pengumuman', async () => {
    const res = await post('dept', { scope: 'department', audience: 'students', pinned: true });
    expect(res.status).toBe(201);
    expect(res.body.data).toMatchObject({ scope: 'department', targetLabel: 'Seluruh jurusan · Mahasiswa', pinned: true });
    const audit = await sql("SELECT metadata FROM audit_logs WHERE action = 'ANNOUNCEMENT_CREATED' AND entity_id = $1", [res.body.data.id]);
    expect(audit.rows[0].metadata).toEqual({ scope: 'department', targetId: expect.any(String) });
  });

  test('admin prodi TRPL menulis untuk rombelnya; admin prodi MI untuk TRPL → 404', async () => {
    const ok = await post('trpl', { scope: 'study_program', classGroupId: ids.gA });
    expect(ok.status).toBe(201);
    expect(ok.body.data.targetLabel).toBe('TRPL · TRPL 3A');
    expect((await post('mi', { scope: 'study_program', studyProgramId: await trplId() })).status).toBe(404);
    expect((await post('mi', { scope: 'study_program', classGroupId: ids.gA })).status).toBe(404);
  });

  test('dosen menulis untuk kelas ampuannya saja; scope jurusan → 403; mahasiswa → 403', async () => {
    expect((await post('l1', { scope: 'class', classId: ids.cA })).status).toBe(201);
    expect((await post('l1', { scope: 'class', classId: ids.cB })).status).toBe(404);
    expect((await post('l1', { scope: 'department' })).status).toBe(403);
    expect((await post('s1', { scope: 'department' })).status).toBe(403);
  });

  test('validasi: saringan angkatan pada scope jurusan, judul 151 karakter, isi > 5000 → 400', async () => {
    expect((await post('dept', { scope: 'department', cohortYear: 2090 })).status).toBe(400);
    expect((await post('dept', { scope: 'department', title: 'x'.repeat(151) })).status).toBe(400);
    expect((await post('dept', { scope: 'department', body: 'x'.repeat(5001) })).status).toBe(400);
    expect((await post('trpl', { scope: 'study_program', cohortYear: 2090, classGroupId: ids.gA })).status).toBe(400);
  });

  test('ubah hanya pembuat; hapus oleh admin jurusan untuk milik dosen; admin prodi MI tidak bisa menghapus kelas TRPL', async () => {
    const created = await post('l1', { scope: 'class', classId: ids.cA });
    const annId = created.body.data.id;
    expect((await as('l2', request(app).put(`${A}/${annId}`)).send({ title: 'Ubah', body: 'x' })).status).toBe(404);
    const edited = await as('l1', request(app).put(`${A}/${annId}`)).send({ title: 'Judul baru', body: 'Isi baru', pinned: true });
    expect(edited.status).toBe(200);
    expect(edited.body.data).toMatchObject({ title: 'Judul baru', pinned: true });
    expect((await as('mi', request(app).delete(`${A}/${annId}`))).status).toBe(404);
    expect((await as('dept', request(app).delete(`${A}/${annId}`))).status).toBe(200);
    expect((await sql('SELECT 1 FROM announcements WHERE id = $1', [annId])).rowCount).toBe(0);
  });
});
