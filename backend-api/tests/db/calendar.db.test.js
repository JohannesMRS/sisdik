/**
 * Fase 4A: kalender akademik (hanya admin jurusan menulis) dan Beranda ringkas GET /home. Database uji, di-rollback.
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
  API, createUser, createPeriod, createClassGroup, createClass, createClassSchedule, createAnnouncement, tokenFor, auth,
} = require('../helpers/api-fixtures');

const suffix = Date.now().toString().slice(-6);
const id = (name) => `KL${suffix}${name}`;
const ids = {};
const tokens = {};
const sql = (text, params) => mockDb.client.query(text, params);
const as = (who, req) => req.set(auth(tokens[who]));
const E = `${API}/academic-events`;
const AE = `${API}/admin/academic-events`;
const event = (fields) => ({ title: 'UTS', kind: 'uts', startsOn: '2088-10-12', endsOn: '2088-10-16', ...fields });

beforeAll(async () => {
  mockDb = await openTestTransaction();
  ids.period = await createPeriod(mockDb, { startYear: 2088, term: 'ganjil', active: true });
  ids.group = await createClassGroup(mockDb, { studyProgramCode: 'TRPL', cohortYear: 2087, section: 'A' });
  ids.l1 = await createUser(mockDb, { identifier: id('L1'), role: 'lecturer', fullName: 'Dosen Satu' });
  ids.s1 = await createUser(mockDb, { identifier: id('S1'), role: 'student', fullName: 'Ani', studyProgramCode: 'TRPL', cohortYear: 2087, classGroupId: ids.group });
  ids.s2 = await createUser(mockDb, { identifier: id('S2'), role: 'student', fullName: 'Budi', studyProgramCode: 'TRPL', cohortYear: 2087, classGroupId: ids.group });
  ids.dept = await createUser(mockDb, { identifier: id('AJ'), role: 'admin', fullName: 'Admin Jurusan' });
  ids.trpl = await createUser(mockDb, { identifier: id('AT'), role: 'admin', fullName: 'Admin TRPL', adminStudyProgramCode: 'TRPL' });
  const course = async (code) => (await sql(
    `INSERT INTO courses (code, name, credits, semester, study_program_id)
     VALUES ($1, $2, 3, 3, (SELECT id FROM study_programs WHERE code = 'TRPL')) RETURNING id`, [id(code), `MK ${code}`],
  )).rows[0].id;
  ids.c1 = await createClass(mockDb, { courseId: await course('A'), classGroupId: ids.group, periodId: ids.period, lecturerIds: [ids.l1], coordinatorId: ids.l1, studentIds: [ids.s1] });
  ids.c2 = await createClass(mockDb, { courseId: await course('B'), classGroupId: ids.group, periodId: ids.period, lecturerIds: [ids.l1], coordinatorId: ids.l1, studentIds: [ids.s1] });
  ids.c3 = await createClass(mockDb, { courseId: await course('C'), classGroupId: ids.group, periodId: ids.period, lecturerIds: [ids.l1], coordinatorId: ids.l1, studentIds: [ids.s2] });
  ids.today = Number((await sql("SELECT EXTRACT(ISODOW FROM now() AT TIME ZONE 'Asia/Jakarta')::int AS d")).rows[0].d);
  ids.todayDate = (await sql("SELECT to_char(now() AT TIME ZONE 'Asia/Jakarta', 'YYYY-MM-DD') AS d")).rows[0].d;
  ids.other = ids.today === 1 ? 2 : 1;
  if (ids.today <= 6) {
    await createClassSchedule(mockDb, { classId: ids.c1, dayOfWeek: ids.today, startTime: '10:00', endTime: '11:40', room: 'R2' });
    await createClassSchedule(mockDb, { classId: ids.c2, dayOfWeek: ids.today, startTime: '07:30', endTime: '09:10', room: 'R1' });
    await createClassSchedule(mockDb, { classId: ids.c3, dayOfWeek: ids.today, startTime: '13:00', endTime: '14:40', room: 'R3' });
  }
  await createClassSchedule(mockDb, { classId: ids.c1, dayOfWeek: ids.other, startTime: '15:00', endTime: '16:00', room: 'R9' });
  for (let n = 1; n <= 7; n += 1) {
    await createAnnouncement(mockDb, { authorId: ids.dept, scope: 'department', title: `${id('')} info ${n}` });
  }
  const day = (offset) => `(now() AT TIME ZONE 'Asia/Jakarta')::date + ${offset}`;
  const at = async (title, from, to) => (await sql(
    `INSERT INTO academic_events (academic_period_id, title, kind, starts_on, ends_on, created_by)
     VALUES ($1, $2, 'lainnya', ${day(from)}, ${day(to)}, $3) RETURNING id`, [ids.period, `${id('')} ${title}`, ids.dept],
  )).rows[0].id;
  await at('sudah lewat', -10, -5);
  await at('berlangsung', -1, 1);
  await at('besok', 1, 1);
  await at('pekan depan', 7, 9);
  await at('bulan depan', 30, 30);
  await at('dua bulan', 60, 60);
  for (const [who, nid] of [['l1', 'L1'], ['s1', 'S1'], ['dept', 'AJ'], ['trpl', 'AT']]) tokens[who] = await tokenFor(app, id(nid));
});

afterAll(async () => {
  await mockDb.rollback();
});

describe('Kalender akademik', () => {
  test('admin prodi tidak boleh menulis → 403', async () => {
    expect((await as('trpl', request(app).post(AE)).send({ ...event(), periodId: ids.period })).status).toBe(403);
  });

  test('validasi: selesai sebelum mulai dan jenis tak dikenal → 400', async () => {
    expect((await as('dept', request(app).post(AE)).send(event({ periodId: ids.period, endsOn: '2088-10-01' }))).status).toBe(400);
    expect((await as('dept', request(app).post(AE)).send(event({ periodId: ids.period, kind: 'ujian' }))).status).toBe(400);
  });

  test('admin jurusan menambah, mengubah, menghapus agenda; audit tercatat', async () => {
    const created = await as('dept', request(app).post(AE)).send(event({ periodId: ids.period, description: 'Ujian tengah semester' }));
    expect(created.status).toBe(201);
    expect(created.body.data).toMatchObject({ title: 'UTS', kind: 'uts', startsOn: '2088-10-12', endsOn: '2088-10-16', periodId: ids.period });
    const eventId = created.body.data.id;
    const updated = await as('dept', request(app).put(`${AE}/${eventId}`)).send(event({ periodId: ids.period, title: 'UTS Ganjil' }));
    expect(updated.body.data.title).toBe('UTS Ganjil');
    expect((await as('dept', request(app).delete(`${AE}/${eventId}`))).status).toBe(200);
    const audit = await sql("SELECT action FROM audit_logs WHERE entity_id = $1 ORDER BY id", [eventId]);
    expect(audit.rows.map((row) => row.action)).toEqual(['ACADEMIC_EVENT_CREATED', 'ACADEMIC_EVENT_UPDATED', 'ACADEMIC_EVENT_DELETED']);
  });

  test('semua peran melihat daftar periode aktif, urut tanggal mulai', async () => {
    const res = await as('s1', request(app).get(E));
    expect(res.status).toBe(200);
    const mine = res.body.data.filter((item) => item.title.startsWith(id(''))).map((item) => item.title.slice(id('').length + 1));
    expect(mine).toEqual(['sudah lewat', 'berlangsung', 'besok', 'pekan depan', 'bulan depan', 'dua bulan']);
    expect((await as('l1', request(app).get(`${E}?periodId=${ids.period}`))).status).toBe(200);
  });
});

describe('Beranda GET /home', () => {
  const titles = (items) => items.filter((item) => item.title.startsWith(id(''))).map((item) => item.title.slice(id('').length + 1));

  test('mahasiswa: jadwal hari ini kelasnya saja urut jam, 5 pengumuman, agenda berlangsung + berikutnya (≤ 4)', async () => {
    const res = await as('s1', request(app).get(`${API}/home`));
    expect(res.status).toBe(200);
    expect(res.body.data.today).toBe(ids.todayDate);
    if (ids.today <= 6) {
      expect(res.body.data.todaySchedule.map((item) => item.room)).toEqual(['R1', 'R2']);
      expect(res.body.data.todaySchedule[0]).toMatchObject({ courseCode: id('B'), classLabel: 'TRPL 3A', startTime: '07:30', endTime: '09:10' });
    } else {
      expect(res.body.data.todaySchedule).toEqual([]);
    }
    expect(res.body.data.announcements).toHaveLength(5);
    expect(titles(res.body.data.events)).toEqual(['berlangsung', 'besok', 'pekan depan', 'bulan depan']);
  });

  test('dosen: jadwal hari ini semua kelas ampuannya', async () => {
    const res = await as('l1', request(app).get(`${API}/home`));
    expect(res.body.data.todaySchedule.map((item) => item.room)).toEqual(ids.today <= 6 ? ['R1', 'R2', 'R3'] : []);
  });

  test('admin: tanpa jadwal, pengumuman = buatan sendiri terbaru', async () => {
    const res = await as('dept', request(app).get(`${API}/home`));
    expect(res.body.data.todaySchedule).toEqual([]);
    expect(res.body.data.announcements).toHaveLength(5);
    expect(res.body.data.announcements.every((item) => item.authorName === 'Admin Jurusan')).toBe(true);
  });
});
