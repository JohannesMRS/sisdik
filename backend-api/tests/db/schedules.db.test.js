/**
 * Fase 4A: jadwal per kelas — bentrok ruang/dosen/rombel, cakupan admin, jadwal di detail kelas & mingguan dosen.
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
const { saveSlot } = require('../../src/modules/schedules/service');
const {
  API, createUser, createPeriod, createClassGroup, createClass, createClassSchedule, tokenFor, auth,
} = require('../helpers/api-fixtures');

const suffix = Date.now().toString().slice(-6);
const id = (name) => `JD${suffix}${name}`;
const ids = {};
const tokens = {};
const sql = (text, params) => mockDb.client.query(text, params);
const as = (who, req) => req.set(auth(tokens[who]));
const slots = (classId) => `${API}/admin/classes/${classId}/schedules`;
const slot = (dayOfWeek, startTime, endTime, room) => ({ dayOfWeek, startTime, endTime, room });

async function course(code, programCode = 'TRPL') {
  return (await sql(
    `INSERT INTO courses (code, name, credits, semester, study_program_id)
     VALUES ($1, $2, 3, 3, (SELECT id FROM study_programs WHERE code = $3)) RETURNING id`, [id(code), `MK ${code}`, programCode],
  )).rows[0].id;
}

beforeAll(async () => {
  mockDb = await openTestTransaction();
  ids.past = await createPeriod(mockDb, { startYear: 2010, term: 'ganjil' });
  ids.period = await createPeriod(mockDb, { startYear: 2093, term: 'ganjil', active: true });
  ids.groupA = await createClassGroup(mockDb, { studyProgramCode: 'TRPL', cohortYear: 2092, section: 'A' });
  ids.groupB = await createClassGroup(mockDb, { studyProgramCode: 'TRPL', cohortYear: 2092, section: 'B' });
  ids.l1 = await createUser(mockDb, { identifier: id('L1'), role: 'lecturer', fullName: 'Dosen Satu' });
  ids.l2 = await createUser(mockDb, { identifier: id('L2'), role: 'lecturer', fullName: 'Dosen Dua' });
  ids.s1 = await createUser(mockDb, {
    identifier: id('S1'), role: 'student', fullName: 'Ani', studyProgramCode: 'TRPL', cohortYear: 2092, classGroupId: ids.groupA,
  });
  await createUser(mockDb, { identifier: id('AJ'), role: 'admin', fullName: 'Admin Jurusan' });
  await createUser(mockDb, { identifier: id('AM'), role: 'admin', fullName: 'Admin MI', adminStudyProgramCode: 'MI' });
  const mk = async (code, groupId, lecturerId, periodId = ids.period) => createClass(mockDb, {
    courseId: await course(code), classGroupId: groupId, periodId, lecturerIds: [lecturerId], coordinatorId: lecturerId, studentIds: groupId === ids.groupA ? [ids.s1] : [],
  });
  ids.a1 = await mk('A1', ids.groupA, ids.l1); // TRPL 3A, Dosen Satu
  ids.a2 = await mk('A2', ids.groupA, ids.l2); // TRPL 3A, Dosen Dua
  ids.b1 = await mk('B1', ids.groupB, ids.l2); // TRPL 3B, Dosen Dua
  ids.old = await mk('OLD', ids.groupB, ids.l2, ids.past);
  ids.slotA1 = await createClassSchedule(mockDb, { classId: ids.a1, dayOfWeek: 1, startTime: '08:00', endTime: '09:40', room: 'A101' });
  tokens.dept = await tokenFor(app, id('AJ'));
  tokens.mi = await tokenFor(app, id('AM'));
  tokens.l1 = await tokenFor(app, id('L1'));
  tokens.s1 = await tokenFor(app, id('S1'));
});

afterAll(async () => {
  await mockDb.rollback();
});

describe('Bentrok jadwal', () => {
  test('ruang sama dan jam beririsan → 409 ROOM_CONFLICT dengan label kelas lain', async () => {
    const res = await as('dept', request(app).post(slots(ids.b1))).send(slot(1, '09:00', '10:40', ' a101 '));
    expect(res.status).toBe(409);
    expect(res.body.error.code).toBe('ROOM_CONFLICT');
    expect(res.body.error.message).toBe(`Ruang A101 sudah dipakai ${id('A1')} TRPL 3A (Senin 08:00–09:40).`);
    expect(res.body.error.details[0]).toMatchObject({ dayOfWeek: 1, startTime: '08:00', endTime: '09:40' });
  });

  test('dosen sama di ruang lain pada jam beririsan → 409 LECTURER_CONFLICT', async () => {
    const lecturerClass = await createClass(mockDb, {
      courseId: await course('L1X'), classGroupId: ids.groupB, periodId: ids.period, lecturerIds: [ids.l1], coordinatorId: ids.l1,
    });
    const res = await as('dept', request(app).post(slots(lecturerClass))).send(slot(1, '09:00', '10:00', 'B202'));
    expect(res.status).toBe(409);
    expect(res.body.error.code).toBe('LECTURER_CONFLICT');
    expect(res.body.error.message).toContain('Dosen Satu sudah mengajar');
  });

  test('rombel sama di ruang lain dengan dosen lain → 409 CLASS_GROUP_CONFLICT', async () => {
    const res = await as('dept', request(app).post(slots(ids.a2))).send(slot(1, '09:00', '10:00', 'C303'));
    expect(res.status).toBe(409);
    expect(res.body.error.code).toBe('CLASS_GROUP_CONFLICT');
    expect(res.body.error.message).toContain('Rombel TRPL 3A sudah ada kuliah');
  });

  test('selesai = mulai bukan bentrok; ruang disimpan huruf besar', async () => {
    const res = await as('dept', request(app).post(slots(ids.b1))).send(slot(1, '09:40', '11:20', ' ab  101 '));
    expect(res.status).toBe(201);
    expect(res.body.data).toEqual([expect.objectContaining({ dayOfWeek: 1, startTime: '09:40', endTime: '11:20', room: 'AB 101' })]);
  });

  test('ubah slot ke jam yang hanya beririsan dengan dirinya sendiri → 200', async () => {
    const res = await as('dept', request(app).put(`${slots(ids.a1)}/${ids.slotA1}`)).send(slot(1, '08:30', '10:00', 'A101'));
    expect(res.status).toBe(200);
    expect(res.body.data[0]).toMatchObject({ startTime: '08:30', endTime: '10:00' });
    await as('dept', request(app).put(`${slots(ids.a1)}/${ids.slotA1}`)).send(slot(1, '08:00', '09:40', 'A101'));
  });

  test('pelanggaran constraint ruang yang lolos pra-cek (balapan) → 409 ROOM_CONFLICT, bukan 500', async () => {
    await sql('SAVEPOINT race');
    await expect(saveSlot(mockDb.client, {
      classId: ids.a2, periodId: ids.period, dayOfWeek: 1, startTime: '08:30', endTime: '09:00', room: 'A101',
    })).rejects.toMatchObject({ status: 409, code: 'ROOM_CONFLICT' });
    await sql('ROLLBACK TO SAVEPOINT race');
  });

  test('ganti pengampu ke dosen yang bentrok → 409 LECTURER_CONFLICT, pengampu tidak berubah', async () => {
    await createClassSchedule(mockDb, { classId: ids.b1, dayOfWeek: 2, startTime: '13:00', endTime: '14:40', room: 'D1' });
    await createClassSchedule(mockDb, { classId: ids.a1, dayOfWeek: 2, startTime: '13:30', endTime: '15:00', room: 'D2' });
    const res = await as('dept', request(app).put(`${API}/admin/classes/${ids.b1}/lecturers`))
      .send({ lecturerIds: [ids.l1], coordinatorId: ids.l1 });
    expect(res.status).toBe(409);
    expect(res.body.error.code).toBe('LECTURER_CONFLICT');
    const team = await sql('SELECT lecturer_id FROM class_lecturers WHERE class_id = $1', [ids.b1]);
    expect(team.rows.map((row) => row.lecturer_id)).toEqual([ids.l2]);
  });
});

describe('Validasi, cakupan, periode', () => {
  test('Minggu, jam di luar 06:00–22:00, selesai ≤ mulai → 400', async () => {
    for (const body of [slot(7, '08:00', '09:00', 'X1'), slot(3, '05:00', '07:00', 'X1'), slot(3, '21:00', '22:30', 'X1'), slot(3, '10:00', '09:00', 'X1')]) {
      const res = await as('dept', request(app).post(slots(ids.a2))).send(body);
      expect(res.status).toBe(400);
    }
  });

  test('admin prodi MI ke kelas TRPL → 404 + ACCESS_DENIED', async () => {
    const res = await as('mi', request(app).post(slots(ids.a2))).send(slot(3, '08:00', '09:00', 'X1'));
    expect(res.status).toBe(404);
    // Audit ACCESS_DENIED memakai koneksi terpisah; di DB uji yang satu transaksi ia ikut ter-rollback
    // bersama savepoint POST, jadi bukti audit diambil dari GET (tanpa transaksi).
    expect((await as('mi', request(app).get(slots(ids.a2)))).status).toBe(404);
    const audit = await sql("SELECT 1 FROM audit_logs WHERE action = 'ACCESS_DENIED' AND entity_id = $1", [ids.a2]);
    expect(audit.rowCount).toBeGreaterThan(0);
  });

  test('kelas periode lampau → 400 PERIOD_CLOSED', async () => {
    const res = await as('dept', request(app).post(slots(ids.old))).send(slot(3, '08:00', '09:00', 'X1'));
    expect(res.status).toBe(400);
    expect(res.body.error.code).toBe('PERIOD_CLOSED');
  });

  test('hapus slot milik kelas lain → 404; hapus slot sendiri → audit CLASS_SCHEDULE_DELETED', async () => {
    const extra = await createClassSchedule(mockDb, { classId: ids.a2, dayOfWeek: 5, startTime: '08:00', endTime: '09:00', room: 'E1' });
    expect((await as('dept', request(app).delete(`${slots(ids.a1)}/${extra}`))).status).toBe(404);
    const res = await as('dept', request(app).delete(`${slots(ids.a2)}/${extra}`));
    expect(res.status).toBe(200);
    const audit = await sql("SELECT 1 FROM audit_logs WHERE action = 'CLASS_SCHEDULE_DELETED' AND entity_id = $1", [extra]);
    expect(audit.rowCount).toBe(1);
  });
});

describe('Jadwal untuk mahasiswa dan dosen', () => {
  test('detail kelas mahasiswa dan dosen memuat jadwal kelas itu saja', async () => {
    const student = await as('s1', request(app).get(`${API}/student/classes/${ids.a1}`));
    expect(student.status).toBe(200);
    expect(student.body.data.schedules).toEqual(expect.arrayContaining([expect.objectContaining({ dayOfWeek: 1, startTime: '08:00', room: 'A101' })]));
    const lecturer = await as('l1', request(app).get(`${API}/lecturer/classes/${ids.a1}`));
    expect(lecturer.body.data.schedules.map((item) => item.room)).toEqual(['A101', 'D2']);
  });

  test('jadwal mingguan dosen dikelompokkan Senin–Sabtu', async () => {
    const res = await as('l1', request(app).get(`${API}/lecturer/schedule`));
    expect(res.status).toBe(200);
    expect(res.body.data.map((day) => day.dayOfWeek)).toEqual([1, 2, 3, 4, 5, 6]);
    expect(res.body.data[0].items[0]).toMatchObject({ courseCode: id('A1'), classLabel: 'TRPL 3A', startTime: '08:00', room: 'A101' });
    expect(res.body.data[3].items).toEqual([]);
  });
});
