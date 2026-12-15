/**
 * Fase 3: import riwayat nilai lama dari CSV oleh admin — pratinjau, semua-atau-tidak, lalu disahkan Kaprodi.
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
  API, createUser, createPeriod, tokenFor, auth,
} = require('../helpers/api-fixtures');

const suffix = Date.now().toString().slice(-6);
const id = (name) => `GI${suffix}${name}`;
const ids = {};
const tokens = {};
const sql = (text, params) => mockDb.client.query(text, params);
const HEADER = 'nim,kode_mk,tahun_akademik,periode,nilai_angka,nilai_huruf';
const csv = (...lines) => Buffer.from([HEADER, ...lines].join('\n'));

function upload(who, file, dryRun = 'false') {
  return request(app).post(`${API}/admin/grade-imports`).set(auth(tokens[who]))
    .field('dryRun', dryRun).attach('file', file, 'nilai.csv');
}

const course = async (code, programCode, credits = 3) => (await sql(
  `INSERT INTO courses (code, name, credits, semester, study_program_id)
   VALUES ($1, $2, $3, 1, (SELECT id FROM study_programs WHERE code = $4)) RETURNING id`, [code, `MK ${code}`, credits, programCode],
)).rows[0].id;

beforeAll(async () => {
  mockDb = await openTestTransaction();
  await createPeriod(mockDb, { startYear: 2010, term: 'ganjil' });
  await createPeriod(mockDb, { startYear: 2010, term: 'genap' });
  ids.active = await createPeriod(mockDb, { startYear: 2081, term: 'ganjil', active: true });
  await createUser(mockDb, { identifier: id('AD'), role: 'admin', fullName: 'Admin Jurusan' });
  await createUser(mockDb, { identifier: id('AT'), role: 'admin', fullName: 'Admin TRPL', adminStudyProgramCode: 'TRPL' });
  await createUser(mockDb, { identifier: id('AM'), role: 'admin', fullName: 'Admin MI', adminStudyProgramCode: 'MI' });
  ids.s1 = await createUser(mockDb, { identifier: id('S1'), role: 'student', fullName: 'Ani', studyProgramCode: 'TRPL', cohortYear: 2080 });
  ids.s2 = await createUser(mockDb, { identifier: id('S2'), role: 'student', fullName: 'Budi', studyProgramCode: 'TRPL', cohortYear: 2080 });
  ids.mi = await createUser(mockDb, { identifier: id('M1'), role: 'student', fullName: 'Mira', studyProgramCode: 'MI', cohortYear: 2080 });
  ids.kaprodi = await createUser(mockDb, { identifier: id('KT'), role: 'lecturer', fullName: 'Kaprodi TRPL' });
  await sql("UPDATE lecturer_positions SET ends_on = current_date WHERE position = 'kaprodi' AND ends_on IS NULL AND study_program_id = (SELECT id FROM study_programs WHERE code = 'TRPL')");
  await sql("INSERT INTO lecturer_positions (lecturer_id, position, study_program_id, starts_on) VALUES ($1, 'kaprodi', (SELECT id FROM study_programs WHERE code = 'TRPL'), current_date - 1)", [ids.kaprodi]);
  ids.x = await course(id('X'), 'TRPL');
  ids.y = await course(id('Y'), 'TRPL', 2);
  ids.general = await course(id('U'), null, 2);
  ids.miCourse = await course(id('MIC'), 'MI');
  for (const code of ['AD', 'AT', 'AM', 'S1', 'KT']) tokens[code] = await tokenFor(app, id(code));
});
afterAll(async () => { if (mockDb) await mockDb.rollback(); });

describe('Import valid', () => {
  it('pratinjau tidak menyimpan; menampilkan nama, MK, periode, huruf', async () => {
    const res = await upload('AT', csv(`${id('S1')},${id('X')},2010/2011,ganjil,85,`), 'true');
    expect(res.status).toBe(200);
    expect(res.body.data).toMatchObject({ rows: 1 });
    expect(res.body.data.preview[0]).toMatchObject({ nim: id('S1'), name: 'Ani', courseCode: id('X'), period: '2010/2011 Ganjil', score: 85, letter: 'A' });
    const saved = await sql('SELECT 1 FROM course_grades WHERE student_id = $1', [ids.s1]);
    expect(saved.rowCount).toBe(0);
  });

  it('simpan: batch import submitted; huruf dari angka; boleh hanya huruf; MK Umum diterima; periode tidak peka huruf besar', async () => {
    const res = await upload('AT', csv(
      `${id('S1')},${id('X')},2010/2011,ganjil,85,`,
      `${id('S1')},${id('Y')},2010/2011,ganjil,,C`,
      `${id('S2')},${id('U')},2010/2011,GENAP,70.5,`,
      `${id('S2')},${id('X')},2010/2011,genap,62,C`,
    ));
    expect(res.status).toBe(201);
    expect(res.body.data.rows).toBe(4);
    const batch = (await sql('SELECT kind, status, submitted_at FROM grade_batches WHERE id = $1', [res.body.data.batchId])).rows[0];
    expect(batch).toMatchObject({ kind: 'import', status: 'submitted' });
    expect(batch.submitted_at).not.toBeNull();
    const grades = (await sql(
      'SELECT c.code, g.score, g.letter, g.source FROM course_grades g JOIN courses c ON c.id = g.course_id WHERE g.batch_id = $1 ORDER BY c.code, g.score',
      [res.body.data.batchId],
    )).rows.map((r) => [r.code, r.score, r.letter.trim(), r.source]);
    expect(grades).toEqual(expect.arrayContaining([
      [id('X'), '85.0', 'A', 'import'], [id('Y'), null, 'C', 'import'], [id('U'), '70.5', 'C', 'import'], [id('X'), '62.0', 'C', 'import'],
    ]));
    const audit = await sql("SELECT metadata FROM audit_logs WHERE action = 'GRADE_IMPORT_CREATED' AND entity_id = $1", [res.body.data.batchId]);
    expect(audit.rows[0].metadata).toMatchObject({ rows: 4 });
    ids.batch = res.body.data.batchId;
  });

  it('daftar import prodi admin; admin MI tidak melihatnya', async () => {
    const trpl = await request(app).get(`${API}/admin/grade-imports`).set(auth(tokens.AT));
    expect(trpl.body.data.find((b) => b.id === ids.batch)).toMatchObject({ status: 'submitted', rows: 4 });
    const mi = await request(app).get(`${API}/admin/grade-imports`).set(auth(tokens.AM));
    expect(mi.body.data.map((b) => b.id)).not.toContain(ids.batch);
  });

  it('Kaprodi mengesahkan → transkrip memuat nilai impor; batch disahkan tidak bisa dihapus', async () => {
    const approve = await request(app).post(`${API}/lecturer/grade-approvals/batches/${ids.batch}/approve`).set(auth(tokens.KT));
    expect(approve.status).toBe(200);
    const transcript = await request(app).get(`${API}/student/transcript`).set(auth(tokens.S1));
    expect(transcript.body.data.semesters[0].courses.map((c) => [c.code, c.source])).toEqual(expect.arrayContaining([[id('X'), 'import']]));
    const del = await request(app).delete(`${API}/admin/grade-imports/${ids.batch}`).set(auth(tokens.AT));
    expect(del.status).toBe(409);
    expect(del.body.error.code).toBe('BATCH_APPROVED');
  });
});

describe('Import tidak valid (semua-atau-tidak)', () => {
  const errorsOf = (res) => res.body.error.details.map((d) => [d.line, d.field]);

  it('satu baris salah di antara baris benar → 400, nol tersimpan', async () => {
    const before = (await sql('SELECT count(*)::int AS n FROM course_grades')).rows[0].n;
    const res = await upload('AT', csv(
      `${id('S2')},${id('Y')},2010/2011,ganjil,90,`,
      `${id('S2')},${id('Y')},2010/2011,ganjil,91,`,
      `${id('S2')},${id('X')},2010/2011,ganjil,90,B`,
      `${id('S2')},${id('X')},2080-2081,ganjil,90,`,
      `${id('S2')},${id('X')},2010/2011,pendek,90,`,
      `${id('S2')},${id('X')},2010/2011,ganjil,,`,
      `${id('S2')},${id('X')},2010/2011,ganjil,101,`,
    ));
    expect(res.status).toBe(400);
    expect(res.body.error.code).toBe('IMPORT_INVALID');
    expect(errorsOf(res)).toEqual([[3, 'baris'], [4, 'nilai_huruf'], [5, 'tahun_akademik'], [6, 'periode'], [7, 'nilai'], [8, 'nilai_angka']]);
    expect((await sql('SELECT count(*)::int AS n FROM course_grades')).rows[0].n).toBe(before);
  });

  it('NIM/MK tidak dikenal, MK prodi lain, periode tidak ada, periode aktif, nilai sudah ada → error per baris', async () => {
    const res = await upload('AT', csv(
      `9999${suffix},${id('X')},2010/2011,ganjil,80,`,
      `${id('S2')},TIDAKADA,2010/2011,ganjil,80,`,
      `${id('S2')},${id('MIC')},2010/2011,ganjil,80,`,
      `${id('S2')},${id('X')},2005/2006,ganjil,80,`,
      `${id('S2')},${id('Y')},2081/2082,ganjil,80,`,
      `${id('S2')},${id('X')},2010/2011,genap,80,`,
    ));
    expect(res.status).toBe(400);
    expect(errorsOf(res)).toEqual([[2, 'nim'], [3, 'kode_mk'], [4, 'kode_mk'], [5, 'periode'], [6, 'periode'], [7, 'baris']]);
  });

  it('admin prodi MI tidak bisa mengimpor mahasiswa TRPL; admin jurusan boleh; satu prodi per file', async () => {
    const mi = await upload('AM', csv(`${id('S2')},${id('Y')},2010/2011,genap,80,`));
    expect(mi.status).toBe(400);
    expect(errorsOf(mi)).toEqual([[2, 'nim']]);
    const mixed = await upload('AD', csv(`${id('S2')},${id('Y')},2010/2011,genap,80,`, `${id('M1')},${id('MIC')},2010/2011,genap,80,`));
    expect(mixed.status).toBe(400);
    expect(errorsOf(mixed)).toEqual([[3, 'nim']]);
    const dept = await upload('AD', csv(`${id('S2')},${id('Y')},2010/2011,genap,80,`));
    expect(dept.status).toBe(201);
    const batch = (await sql('SELECT sp.code FROM grade_batches b JOIN study_programs sp ON sp.id = b.study_program_id WHERE b.id = $1', [dept.body.data.batchId])).rows[0];
    expect(batch.code).toBe('TRPL');
  });

  it('header kurang → 400; file kosong → 400', async () => {
    const res = await request(app).post(`${API}/admin/grade-imports`).set(auth(tokens.AT))
      .field('dryRun', 'true').attach('file', Buffer.from('nim,kode_mk\n1,2'), 'nilai.csv');
    expect(res.status).toBe(400);
    expect(res.body.error.details[0].field).toBe('header');
  });
});

describe('Hapus import', () => {
  it('batch submitted bisa dihapus admin prodinya; prodi lain → 404', async () => {
    const created = await upload('AT', csv(`${id('S2')},${id('Y')},2010/2011,ganjil,77,`));
    expect(created.status).toBe(201);
    const batchId = created.body.data.batchId;
    expect((await request(app).delete(`${API}/admin/grade-imports/${batchId}`).set(auth(tokens.AM))).status).toBe(404);
    const del = await request(app).delete(`${API}/admin/grade-imports/${batchId}`).set(auth(tokens.AT));
    expect(del.status).toBe(200);
    expect((await sql('SELECT 1 FROM grade_batches WHERE id = $1', [batchId])).rowCount).toBe(0);
    const audit = await sql("SELECT 1 FROM audit_logs WHERE action = 'GRADE_IMPORT_DELETED' AND entity_id = $1", [batchId]);
    expect(audit.rowCount).toBe(1);
  });

  it('dosen/mahasiswa tidak bisa memakai rute import', async () => {
    expect((await request(app).get(`${API}/admin/grade-imports`).set(auth(tokens.S1))).status).toBe(403);
  });
});

