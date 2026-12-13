/**
 * Modul admin: CRUD mata kuliah dan dosen pengampu (database uji, di-rollback).
 */
const crypto = require('crypto');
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
const id = (name) => `T${suffix}${name}`;
const code = (name) => `C${suffix}${name}`;
const ids = {};
let adminToken;
const asAdmin = (req) => req.set(auth(adminToken));
const db = (text, params) => mockDb.client.query(text, params);

async function createCourse(body) {
  return asAdmin(request(app).post(`${API}/admin/courses`)).send(body);
}

beforeAll(async () => {
  mockDb = await openTestTransaction();
  await createUser(mockDb, { identifier: id('AD'), role: 'admin', fullName: 'Admin Uji' });
  ids.lecturer = await createUser(mockDb, { identifier: id('L1'), role: 'lecturer', fullName: 'Dosen Aktif' });
  ids.lecturerWithTask = await createUser(mockDb, { identifier: id('L2'), role: 'lecturer', fullName: 'Dosen Bertugas' });
  ids.inactiveLecturer = await createUser(mockDb, { identifier: id('L3'), role: 'lecturer', fullName: 'Dosen Nonaktif' });
  await db('UPDATE users SET is_active = false WHERE id = $1', [ids.inactiveLecturer]);
  ids.student = await createUser(mockDb, { identifier: id('S1'), role: 'student', fullName: 'Mahasiswa', studyProgramCode: 'TRPL' });
  ids.trpl = (await db("SELECT id FROM study_programs WHERE code = 'TRPL'")).rows[0].id;
  ids.tk = (await db("SELECT id FROM study_programs WHERE code = 'TK'")).rows[0].id;
  ids.period = await createPeriod(mockDb, { startYear: 2095, term: 'ganjil', active: true });
  ids.group = await createClassGroup(mockDb, { studyProgramCode: 'TRPL', cohortYear: 2094, section: 'A' });
  adminToken = await tokenFor(app, id('AD'));
});
afterAll(async () => { if (mockDb) await mockDb.rollback(); });

describe('CRUD mata kuliah', () => {
  it('membuat MK prodi dan MK Umum', async () => {
    const prodi = await createCourse({ code: code('A'), name: 'Mobile', credits: 3, semester: 3, studyProgramId: ids.trpl });
    expect(prodi.status).toBe(201);
    expect(prodi.body.data).toMatchObject({ code: code('A'), credits: 3, semester: 3, studyProgram: { id: ids.trpl, code: 'TRPL' } });
    ids.courseA = prodi.body.data.id;
    const general = await createCourse({ code: code('U'), name: 'Pancasila', credits: 2, semester: 3, studyProgramId: null });
    expect(general.status).toBe(201);
    expect(general.body.data.studyProgram).toBeNull();
    ids.courseU = general.body.data.id;
    const audit = await db("SELECT 1 FROM audit_logs WHERE action = 'ADMIN_COURSE_CREATED' AND entity_id = $1", [ids.courseA]);
    expect(audit.rowCount).toBe(1);
  });

  it('kode duplikat → 409 COURSE_CODE_TAKEN', async () => {
    const response = await createCourse({ code: code('A'), name: 'Lain', credits: 3, semester: 3, studyProgramId: null });
    expect(response.status).toBe(409);
    expect(response.body.error.code).toBe('COURSE_CODE_TAKEN');
  });

  it('edit ke kode MK yang sudah ada → 409 COURSE_CODE_TAKEN', async () => {
    const response = await asAdmin(request(app).put(`${API}/admin/courses/${ids.courseU}`))
      .send({ code: code('A'), name: 'Pancasila', credits: 2, semester: 3, studyProgramId: null });
    expect(response.status).toBe(409);
    expect(response.body.error.code).toBe('COURSE_CODE_TAKEN');
  });

  it('SKS, semester, atau prodi tidak sah → 400', async () => {
    expect((await createCourse({ code: code('X'), name: 'X', credits: 7, semester: 3, studyProgramId: null })).status).toBe(400);
    expect((await createCourse({ code: code('X'), name: 'X', credits: 3, semester: 9, studyProgramId: null })).status).toBe(400);
    const unknownProgram = await createCourse({ code: code('X'), name: 'X', credits: 3, semester: 3, studyProgramId: crypto.randomUUID() });
    expect(unknownProgram.status).toBe(400);
    expect(unknownProgram.body.error.code).toBe('VALIDATION_ERROR');
  });

  it('filter semester + prodi hanya mengembalikan MK prodi itu', async () => {
    await createCourse({ code: code('K'), name: 'MK TK', credits: 2, semester: 3, studyProgramId: ids.tk });
    const response = await asAdmin(request(app).get(`${API}/admin/courses?semester=3&studyProgramId=${ids.trpl}`));
    expect(response.status).toBe(200);
    const codes = response.body.data.map((course) => course.code);
    expect(codes).toContain(code('A'));
    expect(codes).not.toContain(code('U'));
    expect(codes).not.toContain(code('K'));
  });

  it('semester/prodi terkunci setelah MK dibuka sebagai kelas; nama & SKS tetap bisa diubah', async () => {
    ids.classA = await createClass(mockDb, {
      courseId: ids.courseA, classGroupId: ids.group, periodId: ids.period,
      lecturerIds: [ids.lecturer], coordinatorId: ids.lecturer, studentIds: [ids.student],
    });
    const detail = await asAdmin(request(app).get(`${API}/admin/courses/${ids.courseA}`));
    expect(detail.body.data.locked).toBe(true);
    const base = { code: code('A'), name: 'Mobile', credits: 3, semester: 3, studyProgramId: ids.trpl };
    const moveSemester = await asAdmin(request(app).put(`${API}/admin/courses/${ids.courseA}`)).send({ ...base, semester: 4 });
    expect(moveSemester.status).toBe(409);
    expect(moveSemester.body.error.code).toBe('COURSE_IN_USE');
    const moveProgram = await asAdmin(request(app).put(`${API}/admin/courses/${ids.courseA}`)).send({ ...base, studyProgramId: ids.tk });
    expect(moveProgram.status).toBe(409);
    const rename = await asAdmin(request(app).put(`${API}/admin/courses/${ids.courseA}`)).send({ ...base, name: 'Pemrograman Mobile', credits: 4 });
    expect(rename.status).toBe(200);
    expect(rename.body.data).toMatchObject({ name: 'Pemrograman Mobile', credits: 4 });
  });

  it('UUID prodi huruf besar dianggap sama (tidak memicu COURSE_IN_USE palsu)', async () => {
    const response = await asAdmin(request(app).put(`${API}/admin/courses/${ids.courseA}`))
      .send({ code: code('A'), name: 'Pemrograman Mobile', credits: 4, semester: 3, studyProgramId: ids.trpl.toUpperCase() });
    expect(response.status).toBe(200);
    expect(response.body.data.studyProgram.id).toBe(ids.trpl);
  });

  it('MK tanpa kelas bisa dihapus; MK yang sudah punya kelas → 409 COURSE_IN_USE', async () => {
    const course = (await createCourse({ code: code('D'), name: 'Hapus', credits: 2, semester: 1, studyProgramId: null })).body.data;
    expect((await asAdmin(request(app).delete(`${API}/admin/courses/${course.id}`))).status).toBe(200);
    const used = await asAdmin(request(app).delete(`${API}/admin/courses/${ids.courseA}`));
    expect(used.status).toBe(409);
    expect(used.body.error.code).toBe('COURSE_IN_USE');
  });

  it('detail MK menampilkan kelasnya beserta dosen dan jumlah anggota; rute dosen pengampu lama sudah tidak ada', async () => {
    const detail = await asAdmin(request(app).get(`${API}/admin/courses/${ids.courseA}`));
    expect(detail.body.data.classes).toEqual([expect.objectContaining({
      id: ids.classA, classGroupName: 'TRPL 3A', memberCount: 1,
      lecturers: [{ name: 'Dosen Aktif', isCoordinator: true }],
    })]);
    expect(detail.body.data.lecturers).toBeUndefined();
    const list = await asAdmin(request(app).get(`${API}/admin/courses?studyProgramId=${ids.trpl}`));
    expect(list.body.data.find((course) => course.id === ids.courseA)).toMatchObject({ classCount: 1, lecturerCount: 1, studentCount: 1 });
    expect((await asAdmin(request(app).post(`${API}/admin/courses/${ids.courseA}/lecturers`)).send({ lecturerId: ids.lecturer })).status).toBe(404);
  });
});
