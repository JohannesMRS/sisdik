/**
 * Fase 2A: link pertemuan per kelas. Dosen pengampu mengatur, mahasiswa anggota melihat. Database uji, di-rollback.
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
const { API, createUser, createPeriod, createClassGroup, createClass, tokenFor, auth } = require('../helpers/api-fixtures');

const suffix = Date.now().toString().slice(-6);
const id = (name) => `MT${suffix}${name}`;
const ids = {};
const tokens = {};
const URL_OK = 'https://meet.google.com/abc-defg-hij';
const put = (who, meetingUrl, classId = ids.class) => request(app)
  .put(`${API}/lecturer/classes/${classId}/meeting-url`).set(auth(tokens[who])).send({ meetingUrl });

beforeAll(async () => {
  mockDb = await openTestTransaction();
  const period = await createPeriod(mockDb, { startYear: 2094, term: 'ganjil', active: true });
  const group = await createClassGroup(mockDb, { studyProgramCode: 'TRPL', cohortYear: 2093, section: 'A' });
  ids.l1 = await createUser(mockDb, { identifier: id('L1'), role: 'lecturer', fullName: 'Dosen Pengampu' });
  ids.l2 = await createUser(mockDb, { identifier: id('L2'), role: 'lecturer', fullName: 'Dosen Lain' });
  ids.s1 = await createUser(mockDb, {
    identifier: id('S1'), role: 'student', fullName: 'Mhs', studyProgramCode: 'TRPL', cohortYear: 2093, classGroupId: group,
  });
  const course = (await mockDb.client.query(
    `INSERT INTO courses (code, name, credits, semester, study_program_id)
     VALUES ($1, 'MK Link', 2, 3, (SELECT id FROM study_programs WHERE code = 'TRPL')) RETURNING id`, [id('C')],
  )).rows[0].id;
  ids.class = await createClass(mockDb, {
    courseId: course, classGroupId: group, periodId: period, lecturerIds: [ids.l1], coordinatorId: ids.l1, studentIds: [ids.s1],
  });
  tokens.l1 = await tokenFor(app, id('L1'));
  tokens.l2 = await tokenFor(app, id('L2'));
  tokens.s1 = await tokenFor(app, id('S1'));
});
afterAll(async () => { if (mockDb) await mockDb.rollback(); });

describe('Link pertemuan kelas', () => {
  test('pengampu menyimpan link; dosen & mahasiswa melihatnya; audit tercatat', async () => {
    const res = await put('l1', URL_OK);
    expect(res.status).toBe(200);
    expect(res.body.data).toEqual({ meetingUrl: URL_OK });

    const lecturerView = await request(app).get(`${API}/lecturer/classes/${ids.class}`).set(auth(tokens.l1));
    expect(lecturerView.body.data.meetingUrl).toBe(URL_OK);
    const lecturerList = await request(app).get(`${API}/lecturer/classes`).set(auth(tokens.l1));
    expect(lecturerList.body.data.find((c) => c.id === ids.class).meetingUrl).toBe(URL_OK);
    const studentView = await request(app).get(`${API}/student/classes/${ids.class}`).set(auth(tokens.s1));
    expect(studentView.body.data.meetingUrl).toBe(URL_OK);
    const studentList = await request(app).get(`${API}/student/classes`).set(auth(tokens.s1));
    expect(studentList.body.data.find((c) => c.id === ids.class).meetingUrl).toBe(URL_OK);

    const audit = await mockDb.client.query(
      `SELECT 1 FROM audit_logs WHERE action = 'CLASS_MEETING_URL_UPDATED' AND entity_id = $1 AND user_id = $2`, [ids.class, ids.l1],
    );
    expect(audit.rowCount).toBe(1);
  });

  test('null menghapus link', async () => {
    expect((await put('l1', null)).status).toBe(200);
    const view = await request(app).get(`${API}/student/classes/${ids.class}`).set(auth(tokens.s1));
    expect(view.body.data.meetingUrl).toBeNull();
  });

  test.each([['http://meet.example.com/x'], ['bukan url'], [`https://x.com/${'a'.repeat(500)}`], ['javascript:alert(1)']])(
    'link tidak valid ditolak: %s', async (value) => {
      const res = await put('l1', value);
      expect(res.status).toBe(400);
      expect(res.body.error.code).toBe('VALIDATION_ERROR');
    },
  );

  test('dosen bukan pengampu → 404 + ACCESS_DENIED; mahasiswa → 403', async () => {
    const res = await put('l2', URL_OK);
    expect(res.status).toBe(404);
    const audit = await mockDb.client.query(
      `SELECT 1 FROM audit_logs WHERE action = 'ACCESS_DENIED' AND entity_id = $1 AND user_id = $2`, [ids.class, ids.l2],
    );
    expect(audit.rowCount).toBe(1);
    expect((await put('s1', URL_OK)).status).toBe(403);
  });
});
