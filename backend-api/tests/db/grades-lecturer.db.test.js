/**
 * Fase 3: nilai akhir kelas oleh dosen — draft, kunci & ajukan (koordinator), revisi setelah disahkan. Database uji, di-rollback.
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
  API, createUser, createPeriod, createClassGroup, createClass, createAttendanceSession, tokenFor, auth,
} = require('../helpers/api-fixtures');

const suffix = Date.now().toString().slice(-6);
const id = (name) => `GL${suffix}${name}`;
const ids = {};
const tokens = {};
const sql = (text, params) => mockDb.client.query(text, params);
const as = (who, req) => req.set(auth(tokens[who]));
const base = (classId = ids.class) => `${API}/lecturer/classes/${classId}/final-grades`;
const save = (who, studentId, score, classId) => as(who, request(app).put(`${base(classId)}/${studentId}`)).send({ score });
const submit = (who, classId) => as(who, request(app).post(`${base(classId)}/submit`));
const view = (who, classId) => as(who, request(app).get(base(classId)));

async function newClass(code, { periodId = ids.period, studentIds = [ids.s1, ids.s2, ids.s3] } = {}) {
  const courseId = (await sql(
    `INSERT INTO courses (code, name, credits, semester, study_program_id)
     VALUES ($1, $2, 3, 3, (SELECT id FROM study_programs WHERE code = 'TRPL')) RETURNING id`, [id(code), `MK ${code}`],
  )).rows[0].id;
  return createClass(mockDb, {
    courseId, classGroupId: ids.group, periodId, lecturerIds: [ids.coord, ids.member], coordinatorId: ids.coord, studentIds,
  });
}

beforeAll(async () => {
  mockDb = await openTestTransaction();
  ids.period = await createPeriod(mockDb, { startYear: 2096, term: 'ganjil', active: true });
  ids.future = await createPeriod(mockDb, { startYear: 2099, term: 'genap' });
  ids.group = await createClassGroup(mockDb, { studyProgramCode: 'TRPL', cohortYear: 2095, section: 'A' });
  ids.coord = await createUser(mockDb, { identifier: id('LC'), role: 'lecturer', fullName: 'Koordinator' });
  ids.member = await createUser(mockDb, { identifier: id('LM'), role: 'lecturer', fullName: 'Anggota Tim' });
  ids.outsider = await createUser(mockDb, { identifier: id('LO'), role: 'lecturer', fullName: 'Dosen Luar' });
  const student = (n, name) => createUser(mockDb, {
    identifier: id(`S${n}`), role: 'student', fullName: name, studyProgramCode: 'TRPL', cohortYear: 2095, classGroupId: ids.group,
  });
  ids.s1 = await student(1, 'Ani');
  ids.s2 = await student(2, 'Budi');
  ids.s3 = await student(3, 'Cici');
  ids.class = await newClass('A');
  for (const who of ['coord', 'member', 'outsider']) tokens[who] = await tokenFor(app, id({ coord: 'LC', member: 'LM', outsider: 'LO' }[who]));
});
afterAll(async () => { if (mockDb) await mockDb.rollback(); });

describe('Draft nilai akhir', () => {
  it('belum ada batch: daftar anggota dengan acuan tugas & hadir, nilai kosong', async () => {
    // Acuan: dua tugas dinilai 80 dan 90 → rata-rata 85; satu sesi tertutup, Ani hadir → 100%.
    const assignmentIds = [];
    for (const title of ['T1', 'T2']) {
      assignmentIds.push((await sql(
        `INSERT INTO assignments (class_id, title, description, deadline, created_by)
         VALUES ($1, $2, 'Soal', now() - interval '1 day', $3) RETURNING id`, [ids.class, title, ids.coord],
      )).rows[0].id);
    }
    await sql('INSERT INTO assignment_grades (assignment_id, student_id, score, graded_by) VALUES ($1, $2, 80, $3), ($4, $2, 90, $3)',
      [assignmentIds[0], ids.s1, ids.coord, assignmentIds[1]]);
    const session = await createAttendanceSession(mockDb, { classId: ids.class, lecturerId: ids.coord, meetingNumber: 1, closed: true });
    await sql("INSERT INTO attendance_records (session_id, student_id, status, method) VALUES ($1, $2, 'hadir', 'code')", [session.id, ids.s1]);

    const res = await view('member');
    expect(res.status).toBe(200);
    expect(res.body.data.batch).toBeNull();
    expect(res.body.data.isCoordinator).toBe(false);
    const ani = res.body.data.students.find((s) => s.studentId === ids.s1);
    expect(ani).toMatchObject({ name: 'Ani', nim: id('S1'), removed: false, score: null, letter: null, assignmentAverage: 85, attendancePercent: 100, revision: null });
    expect(res.body.data.students.find((s) => s.studentId === ids.s2)).toMatchObject({ assignmentAverage: null, attendancePercent: 0 });
  });

  it('anggota tim menyimpan draft; huruf dihitung; audit mencatat dari-ke', async () => {
    const first = await save('member', ids.s1, 85);
    expect(first.status).toBe(200);
    expect(first.body.data).toMatchObject({ score: 85, letter: 'A' });
    await save('member', ids.s1, 80.5);
    const audit = await sql("SELECT metadata FROM audit_logs WHERE action = 'FINAL_GRADE_SAVED' AND user_id = $1 ORDER BY created_at", [ids.member]);
    expect(audit.rows.map((r) => [r.metadata.from, r.metadata.to])).toEqual([[null, 85], [85, 80.5]]);
    const res = await view('coord');
    expect(res.body.data.batch).toMatchObject({ status: 'draft' });
    expect(res.body.data.isCoordinator).toBe(true);
    expect(res.body.data.students.find((s) => s.studentId === ids.s1)).toMatchObject({ score: 80.5, letter: 'B' });
  });

  it('angka di luar 0–100 atau lebih dari 1 desimal → 400', async () => {
    expect((await save('coord', ids.s1, 101)).status).toBe(400);
    expect((await save('coord', ids.s1, 85.25)).status).toBe(400);
  });

  it('dosen luar → 404 + ACCESS_DENIED; mahasiswa bukan anggota → 404', async () => {
    expect((await view('outsider')).status).toBe(404);
    expect((await save('outsider', ids.s1, 70)).status).toBe(404);
    const denied = await sql("SELECT 1 FROM audit_logs WHERE action = 'ACCESS_DENIED' AND user_id = $1", [ids.outsider]);
    expect(denied.rowCount).toBeGreaterThan(0);
    const stranger = await createUser(mockDb, { identifier: id('SX'), role: 'student', fullName: 'Asing', studyProgramCode: 'TRPL' });
    expect((await save('coord', stranger, 70)).status).toBe(404);
  });

  it('kelas periode mendatang → 400 PERIOD_NOT_STARTED', async () => {
    const futureClass = await newClass('F', { periodId: ids.future });
    const res = await save('coord', ids.s1, 70, futureClass);
    expect(res.status).toBe(400);
    expect(res.body.error.code).toBe('PERIOD_NOT_STARTED');
  });
});

describe('Kunci & ajukan', () => {
  it('bukan koordinator → 403 COORDINATOR_ONLY', async () => {
    const res = await submit('member');
    expect(res.status).toBe(403);
    expect(res.body.error.code).toBe('COORDINATOR_ONLY');
  });

  it('anggota aktif belum dinilai → 400 GRADES_INCOMPLETE; anggota dikeluarkan tidak wajib', async () => {
    const res = await submit('coord');
    expect(res.status).toBe(400);
    expect(res.body.error.code).toBe('GRADES_INCOMPLETE');
    await save('coord', ids.s2, 60);
    await sql('UPDATE class_members SET removed_at = now() WHERE class_id = $1 AND student_id = $2', [ids.class, ids.s3]);
    const ok = await submit('coord');
    expect(ok.status).toBe(200);
    expect(ok.body.data).toMatchObject({ status: 'submitted' });
    const listed = await view('coord');
    expect(listed.body.data.students.find((s) => s.studentId === ids.s3)).toMatchObject({ removed: true });
  });

  it('setelah diajukan simpan → 409 BATCH_LOCKED; ajukan ulang → 409', async () => {
    const res = await save('member', ids.s1, 90);
    expect(res.status).toBe(409);
    expect(res.body.error.code).toBe('BATCH_LOCKED');
    expect((await submit('coord')).status).toBe(409);
  });

  it('dikembalikan Kaprodi: boleh diedit dan diajukan ulang', async () => {
    await sql("UPDATE grade_batches SET status = 'returned', review_note = 'Cek nilai Budi' WHERE class_id = $1", [ids.class]);
    const listed = await view('member');
    expect(listed.body.data.batch).toMatchObject({ status: 'returned', reviewNote: 'Cek nilai Budi' });
    expect((await save('member', ids.s2, 65)).status).toBe(200);
    expect((await submit('coord')).body.data.status).toBe('submitted');
  });
});

describe('Revisi', () => {
  const revise = (who, studentId, body, classId = ids.class) =>
    as(who, request(app).post(`${base(classId)}/${studentId}/revisions`)).send(body);

  it('belum disahkan → 409 GRADE_NOT_APPROVED', async () => {
    const res = await revise('coord', ids.s1, { score: 90, reason: 'Salah input' });
    expect(res.status).toBe(409);
    expect(res.body.error.code).toBe('GRADE_NOT_APPROVED');
  });

  it('setelah disahkan: 201 pending; kedua → 409 REVISION_PENDING; alasan wajib', async () => {
    await sql("UPDATE grade_batches SET status = 'approved' WHERE class_id = $1", [ids.class]);
    expect((await revise('member', ids.s1, { score: 90 })).status).toBe(400);
    const res = await revise('member', ids.s1, { score: 90, reason: 'Nilai UAS terlewat' });
    expect(res.status).toBe(201);
    expect(res.body.data).toMatchObject({ status: 'pending', oldScore: 80.5, oldLetter: 'B', newScore: 90, newLetter: 'A' });
    const again = await revise('coord', ids.s1, { score: 95, reason: 'Lagi' });
    expect(again.status).toBe(409);
    expect(again.body.error.code).toBe('REVISION_PENDING');
    const listed = await view('coord');
    expect(listed.body.data.students.find((s) => s.studentId === ids.s1).revision).toMatchObject({ status: 'pending', newScore: 90 });
    const audit = await sql("SELECT 1 FROM audit_logs WHERE action = 'GRADE_REVISION_REQUESTED' AND user_id = $1", [ids.member]);
    expect(audit.rowCount).toBe(1);
  });

  it('nilai yang sudah disahkan tidak bisa diubah lewat simpan draft', async () => {
    const res = await save('coord', ids.s2, 99);
    expect(res.status).toBe(409);
    expect(res.body.error.code).toBe('BATCH_LOCKED');
  });
});
