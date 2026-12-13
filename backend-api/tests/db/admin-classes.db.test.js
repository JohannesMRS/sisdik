/**
 * Kelas per rombel (Fase 1B): buka kelas, dosen + koordinator, anggota, sinkron rombel. Database uji, di-rollback.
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
const { API, createUser, createPeriod, createClassGroup, tokenFor, auth } = require('../helpers/api-fixtures');

const suffix = Date.now().toString().slice(-6);
const id = (name) => `K${suffix}${name}`;
const ids = {};
const tokens = {};
const as = (who) => (req) => req.set(auth(tokens[who]));

async function insertCourse(code, programCode, semester) {
  return (await mockDb.client.query(
    `INSERT INTO courses (code, name, credits, semester, study_program_id)
     VALUES ($1, $1, 3, $3, (SELECT id FROM study_programs WHERE code = $2)) RETURNING id`,
    [code, programCode, semester],
  )).rows[0].id;
}

const openClasses = (who, groupId, courses) => as(who)(request(app).post(`${API}/admin/class-groups/${groupId}/classes`).send({ courses }));
const one = (courseId, lecturerIds = [ids.l1, ids.l2], coordinatorId = ids.l1) => ({ courseId, lecturerIds, coordinatorId });

beforeAll(async () => {
  mockDb = await openTestTransaction();
  ids.period = await createPeriod(mockDb, { startYear: 2091, term: 'ganjil', active: true });
  ids.groupA = await createClassGroup(mockDb, { studyProgramCode: 'TRPL', cohortYear: 2090, section: 'A' });
  ids.groupB = await createClassGroup(mockDb, { studyProgramCode: 'TRPL', cohortYear: 2090, section: 'B' });
  ids.groupMi = await createClassGroup(mockDb, { studyProgramCode: 'MI', cohortYear: 2090, section: 'A' });
  ids.dept = await createUser(mockDb, { identifier: id('AD'), role: 'admin', fullName: 'Admin Jurusan' });
  ids.trpl = await createUser(mockDb, { identifier: id('AT'), role: 'admin', fullName: 'Admin TRPL', adminStudyProgramCode: 'TRPL' });
  ids.mi = await createUser(mockDb, { identifier: id('AM'), role: 'admin', fullName: 'Admin MI', adminStudyProgramCode: 'MI' });
  ids.l1 = await createUser(mockDb, { identifier: id('L1'), role: 'lecturer', fullName: 'Dosen Satu' });
  ids.l2 = await createUser(mockDb, { identifier: id('L2'), role: 'lecturer', fullName: 'Dosen Dua' });
  ids.lOff = await createUser(mockDb, { identifier: id('L3'), role: 'lecturer', fullName: 'Dosen Nonaktif' });
  await mockDb.client.query('UPDATE users SET is_active = false WHERE id = $1', [ids.lOff]);
  const student = (name, groupId, programCode = 'TRPL', status = 'aktif') => createUser(mockDb, {
    identifier: id(name), role: 'student', fullName: `Mhs ${name}`, studyProgramCode: programCode, cohortYear: 2090, classGroupId: groupId, status,
  });
  ids.s1 = await student('S1', ids.groupA);
  ids.sCuti = await student('S2', ids.groupA, 'TRPL', 'cuti');
  ids.sB = await student('S3', ids.groupB);
  ids.sMi = await student('S4', ids.groupMi, 'MI');
  ids.c1 = await insertCourse(id('C1'), 'TRPL', 3);
  ids.c2 = await insertCourse(id('C2'), 'TRPL', 3);
  ids.cOther = await insertCourse(id('C3'), 'TRPL', 5);
  ids.cMi = await insertCourse(id('C4'), 'MI', 3);
  for (const who of ['dept', 'trpl', 'mi']) tokens[who] = await tokenFor(app, id({ dept: 'AD', trpl: 'AT', mi: 'AM' }[who]));
});
afterAll(async () => { if (mockDb) await mockDb.rollback(); });

const membersOf = async (classId) => (await mockDb.client.query(
  'SELECT student_id, source, removed_at FROM class_members WHERE class_id = $1 ORDER BY student_id', [classId],
)).rows;
const classOf = async (courseId, groupId) => (await mockDb.client.query(
  'SELECT id FROM classes WHERE course_id = $1 AND class_group_id = $2', [courseId, groupId],
)).rows[0]?.id;

describe('buka kelas', () => {
  it('menawarkan MK semester rombel dan membuka 2 kelas; hanya mahasiswa aktif yang disalin', async () => {
    const before = await as('trpl')(request(app).get(`${API}/admin/class-groups/${ids.groupA}/classes`));
    expect(before.status).toBe(200);
    expect(before.body.data.semester).toBe(3);
    const offered = before.body.data.offerableCourses.map((course) => course.id);
    expect(offered).toEqual(expect.arrayContaining([ids.c1, ids.c2]));
    expect(offered).not.toContain(ids.cOther);
    expect(offered).not.toContain(ids.cMi);

    const response = await openClasses('trpl', ids.groupA, [one(ids.c1), one(ids.c2, [ids.l2], ids.l2)]);
    expect(response.status).toBe(201);
    expect(response.body.data.created).toBe(2);
    const classId = await classOf(ids.c1, ids.groupA);
    expect((await membersOf(classId)).map((row) => row.student_id)).toEqual([ids.s1]);

    const after = await as('trpl')(request(app).get(`${API}/admin/class-groups/${ids.groupA}/classes`));
    expect(after.body.data.classes).toHaveLength(2);
    expect(after.body.data.offerableCourses.map((course) => course.id)).not.toContain(ids.c1);
    const audit = await mockDb.client.query("SELECT 1 FROM audit_logs WHERE user_id = $1 AND action = 'ADMIN_CLASS_CREATED'", [ids.trpl]);
    expect(audit.rowCount).toBe(2);
  });

  it('MK semester lain atau prodi lain → 400 INVALID_COURSE_SELECTION', async () => {
    expect((await openClasses('trpl', ids.groupB, [one(ids.cOther)])).body.error.code).toBe('INVALID_COURSE_SELECTION');
    expect((await openClasses('trpl', ids.groupB, [one(ids.cMi)])).body.error.code).toBe('INVALID_COURSE_SELECTION');
  });

  it('koordinator bukan pengampu → 400 COORDINATOR_REQUIRED; dosen nonaktif → 400 LECTURER_INACTIVE', async () => {
    const coordinator = await openClasses('trpl', ids.groupB, [one(ids.c1, [ids.l1], ids.l2)]);
    expect(coordinator.status).toBe(400);
    expect(coordinator.body.error.code).toBe('COORDINATOR_REQUIRED');
    const inactive = await openClasses('trpl', ids.groupB, [one(ids.c1, [ids.lOff], ids.lOff)]);
    expect(inactive.body.error.code).toBe('LECTURER_INACTIVE');
    expect(await classOf(ids.c1, ids.groupB)).toBeUndefined();
  });

  it('membuka MK yang sama lagi → 409 CLASS_EXISTS', async () => {
    const response = await openClasses('trpl', ids.groupA, [one(ids.c1)]);
    expect(response.status).toBe(409);
    expect(response.body.error.code).toBe('CLASS_EXISTS');
  });

  it('admin MI membuka/melihat kelas rombel TRPL → 404', async () => {
    expect((await openClasses('mi', ids.groupA, [one(ids.c2)])).status).toBe(404);
    const classId = await classOf(ids.c1, ids.groupA);
    expect((await as('mi')(request(app).get(`${API}/admin/classes/${classId}`))).status).toBe(404);
  });
});

describe('detail, dosen, anggota', () => {
  it('detail kelas menampilkan dosen dengan koordinator dan anggota', async () => {
    const classId = await classOf(ids.c1, ids.groupA);
    const response = await as('trpl')(request(app).get(`${API}/admin/classes/${classId}`));
    expect(response.status).toBe(200);
    expect(response.body.data.lecturers.filter((row) => row.isCoordinator).map((row) => row.id)).toEqual([ids.l1]);
    expect(response.body.data.members.map((row) => row.id)).toEqual([ids.s1]);
    expect(response.body.data.period.isActive).toBe(true);
  });

  it('ganti dosen: koordinator wajib ada di daftar dan daftar tidak boleh kosong', async () => {
    const classId = await classOf(ids.c1, ids.groupA);
    const url = `${API}/admin/classes/${classId}/lecturers`;
    expect((await as('trpl')(request(app).put(url).send({ lecturerIds: [], coordinatorId: ids.l1 }))).status).toBe(400);
    expect((await as('trpl')(request(app).put(url).send({ lecturerIds: [ids.l1], coordinatorId: ids.l2 }))).body.error.code).toBe('COORDINATOR_REQUIRED');
    const ok = await as('trpl')(request(app).put(url).send({ lecturerIds: [ids.l2], coordinatorId: ids.l2 }));
    expect(ok.status).toBe(200);
    expect(ok.body.data.lecturers).toEqual([expect.objectContaining({ id: ids.l2, isCoordinator: true })]);
  });

  it('keluarkan lalu tambah kembali anggota; mahasiswa prodi lain → 400; duplikat → 409', async () => {
    const classId = await classOf(ids.c1, ids.groupA);
    const base = `${API}/admin/classes/${classId}/members`;
    expect((await as('trpl')(request(app).delete(`${base}/${ids.s1}`))).status).toBe(200);
    expect((await membersOf(classId))[0].removed_at).not.toBeNull();
    expect((await as('trpl')(request(app).post(base).send({ studentId: ids.s1 }))).status).toBe(201);
    expect((await membersOf(classId))[0]).toMatchObject({ removed_at: null, source: 'manual' });
    expect((await as('trpl')(request(app).post(base).send({ studentId: ids.s1 }))).body.error.code).toBe('MEMBER_EXISTS');
    expect((await as('trpl')(request(app).post(base).send({ studentId: ids.sMi }))).body.error.code).toBe('STUDENT_OTHER_PROGRAM');
    expect((await as('trpl')(request(app).post(base).send({ studentId: ids.sB }))).status).toBe(201);
  });

  it('kelas yang punya tugas tidak bisa dihapus; kelas kosong bisa', async () => {
    const withTask = await classOf(ids.c2, ids.groupA);
    await mockDb.client.query(
      `INSERT INTO assignments (class_id, created_by, title, deadline) VALUES ($1, $2, 'T', now() + interval '1 day')`,
      [withTask, ids.l2],
    );
    const blocked = await as('trpl')(request(app).delete(`${API}/admin/classes/${withTask}`));
    expect(blocked.status).toBe(409);
    expect(blocked.body.error.code).toBe('CLASS_HAS_ASSIGNMENTS');
    await openClasses('trpl', ids.groupB, [one(ids.c2)]);
    const empty = await classOf(ids.c2, ids.groupB);
    expect((await as('trpl')(request(app).delete(`${API}/admin/classes/${empty}`))).status).toBe(200);
    expect(await classOf(ids.c2, ids.groupB)).toBeUndefined();
  });
});

describe('sinkron rombel', () => {
  it('pindah rombel → masuk kelas rombel baru, keanggotaan lama tetap', async () => {
    await openClasses('trpl', ids.groupB, [one(ids.c2)]);
    const classB = await classOf(ids.c2, ids.groupB);
    const classA = await classOf(ids.c2, ids.groupA);
    const moved = await as('trpl')(request(app).put(`${API}/admin/students/${ids.s1}`).send({ classGroupId: ids.groupB }));
    expect(moved.status).toBe(200);
    expect((await membersOf(classB)).map((row) => row.student_id)).toContain(ids.s1);
    expect((await membersOf(classA)).find((row) => row.student_id === ids.s1)).toMatchObject({ removed_at: null });
  });

  it('mahasiswa baru di rombel berkelas langsung jadi anggota', async () => {
    const created = await as('trpl')(request(app).post(`${API}/admin/students`)
      .send({ fullName: 'Mhs Baru', nim: id('N1'), cohortYear: 2090, classGroupId: ids.groupA }));
    expect(created.status).toBe(201);
    const classA = await classOf(ids.c2, ids.groupA);
    expect((await membersOf(classA)).map((row) => row.student_id)).toContain(created.body.data.id);
  });

  it('import CSV ke rombel berkelas → anggota kelas', async () => {
    const csv = `nim,nama,angkatan,rombel,email\n${id('I1')},Mhs Import,2090,A,\n`;
    const response = await as('trpl')(request(app).post(`${API}/admin/students/import`)
      .field('dryRun', 'false').attach('file', Buffer.from(csv), 'mhs.csv'));
    expect(response.status).toBe(200);
    const student = (await mockDb.client.query('SELECT id FROM users WHERE identifier = $1', [id('I1')])).rows[0].id;
    const classA = await classOf(ids.c2, ids.groupA);
    expect((await membersOf(classA)).map((row) => row.student_id)).toContain(student);
  });

  it('tanpa periode aktif → 400 NO_ACTIVE_PERIOD', async () => {
    await mockDb.client.query('UPDATE academic_periods SET is_active = false WHERE is_active');
    const response = await openClasses('trpl', ids.groupB, [one(ids.c1)]);
    expect(response.status).toBe(400);
    expect(response.body.error.code).toBe('NO_ACTIVE_PERIOD');
    await mockDb.client.query('UPDATE academic_periods SET is_active = true WHERE id = $1', [ids.period]);
  });
});
