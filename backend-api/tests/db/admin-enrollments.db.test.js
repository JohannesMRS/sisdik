/**
 * Modul admin: mata kuliah mahasiswa per semester (database uji, di-rollback).
 * MK uji: A & B (TRPL, smt 3), C (TK, smt 3), D (Umum, smt 3), E (TRPL, smt 4), F (Umum, smt 4).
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
const id = (name) => `T${suffix}${name}`;
const code = (name) => `E${suffix}${name}`;
const ids = {};
let adminToken;
const asAdmin = (req) => req.set(auth(adminToken));
const db = (text, params) => mockDb.client.query(text, params);
const TERM = '2026/2027 Ganjil';

const optionsUrl = (studentId, semester) => `${API}/admin/students/${studentId}/semesters/${semester}/course-options`;
const saveUrl = (studentId, semester) => `${API}/admin/students/${studentId}/semesters/${semester}/courses`;
const save = (courseIds, academicTerm = TERM, semester = 3, studentId = ids.student) =>
  asAdmin(request(app).put(saveUrl(studentId, semester))).send({ academicTerm, courseIds });

async function insertCourse(name, semester, programCode, credits = 3) {
  return (await db(
    `INSERT INTO courses (code, name, credits, semester, study_program_id)
     VALUES ($1, $2, $3, $4, (SELECT id FROM study_programs WHERE code = $5)) RETURNING id`,
    [code(name), `MK ${name}`, credits, semester, programCode],
  )).rows[0].id;
}

beforeAll(async () => {
  mockDb = await openTestTransaction();
  ids.admin = await createUser(mockDb, { identifier: id('AD'), role: 'admin', fullName: 'Admin Uji' });
  ids.lecturer = await createUser(mockDb, { identifier: id('L1'), role: 'lecturer', fullName: 'Dosen' });
  ids.student = await createUser(mockDb, { identifier: id('S1'), role: 'student', fullName: 'Mahasiswa', studyProgramCode: 'TRPL' });
  ids.noProgram = await createUser(mockDb, { identifier: id('S2'), role: 'student', fullName: 'Tanpa Prodi' });
  ids.A = await insertCourse('A', 3, 'TRPL');
  ids.B = await insertCourse('B', 3, 'TRPL');
  ids.C = await insertCourse('C', 3, 'TK');
  ids.D = await insertCourse('D', 3, null, 2);
  ids.E = await insertCourse('E', 4, 'TRPL');
  ids.F = await insertCourse('F', 4, null);
  adminToken = await tokenFor(app, id('AD'));
});
afterAll(async () => { if (mockDb) await mockDb.rollback(); });

const optionCodes = (body) => body.data.options.map((option) => option.code);

it('semester belum diatur: MK prodi + Umum, semua tercentang', async () => {
  const response = await asAdmin(request(app).get(optionsUrl(ids.student, 3)));
  expect(response.status).toBe(200);
  expect(response.body.data).toMatchObject({ semester: 3, academicTerm: null, configured: false });
  expect(optionCodes(response.body)).toEqual([code('A'), code('B'), code('D')]);
  expect(response.body.data.options.every((option) => option.selected)).toBe(true);
  expect(response.body.data.options.find((option) => option.code === code('D'))).toMatchObject({ isGeneral: true, otherProgram: false });
});

it('menyimpan semester 3 dan mencatat audit', async () => {
  const response = await save([ids.A, ids.D]);
  expect(response.status).toBe(200);
  expect(response.body.data).toMatchObject({ semester: 3, academicTerm: TERM, courseCount: 2, credits: 5 });
  const options = await asAdmin(request(app).get(optionsUrl(ids.student, 3)));
  expect(options.body.data.configured).toBe(true);
  const selected = options.body.data.options.filter((option) => option.selected).map((option) => option.code);
  expect(selected).toEqual([code('A'), code('D')]);
  const detail = await asAdmin(request(app).get(`${API}/admin/students/${ids.student}`));
  expect(detail.body.data.semesters).toEqual([expect.objectContaining({ semester: 3, courseCount: 2, credits: 5 })]);
  const audit = await db("SELECT metadata FROM audit_logs WHERE action = 'ADMIN_STUDENT_COURSES_SET' AND entity_id = $1", [ids.student]);
  expect(audit.rows[0].metadata).toMatchObject({ semester: 3, academicTerm: TERM, added: [code('A'), code('D')], removed: [] });
});

it('UUID MK huruf besar tidak dianggap MK yang dilepas', async () => {
  const response = await save([ids.A.toUpperCase(), ids.D.toUpperCase()]);
  expect(response.status).toBe(200);
  expect(response.body.data.courseCount).toBe(2);
  const audit = await db(
    "SELECT metadata FROM audit_logs WHERE action = 'ADMIN_STUDENT_COURSES_SET' AND entity_id = $1 ORDER BY id DESC LIMIT 1",
    [ids.student],
  );
  expect(audit.rows[0].metadata).toMatchObject({ added: [], removed: [] });
});

it('MK prodi lain atau semester lain → 400 INVALID_COURSE_SELECTION', async () => {
  const otherProgram = await save([ids.C]);
  expect(otherProgram.status).toBe(400);
  expect(otherProgram.body.error.code).toBe('INVALID_COURSE_SELECTION');
  const otherSemester = await save([ids.E]);
  expect(otherSemester.status).toBe(400);
  expect(otherSemester.body.error.code).toBe('INVALID_COURSE_SELECTION');
});

it('tahun akademik dan semester path divalidasi', async () => {
  expect((await save([ids.A], '2026/2028 Ganjil')).status).toBe(400);
  expect((await save([ids.A], '2026/2027 Pendek')).status).toBe(400);
  expect((await asAdmin(request(app).get(optionsUrl(ids.student, 9)))).status).toBe(400);
  expect((await asAdmin(request(app).get(optionsUrl(ids.student, 'x')))).status).toBe(400);
});

it('mahasiswa tanpa prodi → 400 STUDENT_NO_PROGRAM', async () => {
  const response = await save([ids.D], TERM, 3, ids.noProgram);
  expect(response.status).toBe(400);
  expect(response.body.error.code).toBe('STUDENT_NO_PROGRAM');
});

it('MK yang sudah ada pengumpulan tidak bisa dilepas → 409 COURSE_HAS_SUBMISSIONS', async () => {
  const assignmentId = (await db(
    "INSERT INTO assignments (course_id, created_by, title, deadline) VALUES ($1, $2, 'Tugas', now() + interval '7 days') RETURNING id",
    [ids.A, ids.lecturer],
  )).rows[0].id;
  await db(
    `INSERT INTO assignment_submissions (assignment_id, student_id, original_filename, stored_filename, mime_type, size_bytes, sha256)
     VALUES ($1, $2, 'a.pdf', $3, 'application/pdf', 10, repeat('b', 64))`,
    [assignmentId, ids.student, `${suffix}-uji.pdf`],
  );
  const options = await asAdmin(request(app).get(optionsUrl(ids.student, 3)));
  expect(options.body.data.options.find((option) => option.id === ids.A).locked).toBe(true);
  const response = await save([ids.D]);
  expect(response.status).toBe(409);
  expect(response.body.error.code).toBe('COURSE_HAS_SUBMISSIONS');
  expect(response.body.error.message).toContain(code('A'));
  const detail = await asAdmin(request(app).get(`${API}/admin/students/${ids.student}`));
  expect(detail.body.data.semesters[0].courseCount).toBe(2);
});

it('setelah ganti prodi, MK prodi lama tetap tampil (Prodi lain) dan lolos simpan', async () => {
  const tk = (await db("SELECT id FROM study_programs WHERE code = 'TK'")).rows[0].id;
  await asAdmin(request(app).put(`${API}/admin/students/${ids.student}`)).send({ studyProgramId: tk });
  const options = await asAdmin(request(app).get(optionsUrl(ids.student, 3)));
  expect(options.body.data.options.find((option) => option.id === ids.A)).toMatchObject({ otherProgram: true, selected: true });
  expect(optionCodes(options.body)).toContain(code('C'));
  expect(optionCodes(options.body)).not.toContain(code('B'));
  const response = await save([ids.A, ids.C, ids.D]);
  expect(response.status).toBe(200);
  expect(response.body.data.courseCount).toBe(3);
});

it('mengosongkan semester tanpa pengumpulan', async () => {
  expect((await save([ids.F], TERM, 4)).status).toBe(200);
  const response = await save([], TERM, 4);
  expect(response.status).toBe(200);
  expect(response.body.data).toMatchObject({ semester: 4, courseCount: 0, credits: 0, courses: [] });
  const detail = await asAdmin(request(app).get(`${API}/admin/students/${ids.student}`));
  expect(detail.body.data.semesters.map((group) => group.semester)).toEqual([3]);
});
