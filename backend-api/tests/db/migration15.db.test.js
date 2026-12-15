/**
 * Migrasi 15: kolom profil diperluas dan indeks audit. Database uji, di-rollback.
 */
const { openTestTransaction } = require('../helpers/test-db');
const { createUser } = require('../helpers/api-fixtures');

let db;
const suffix = Date.now().toString().slice(-6);

async function errorCode(sql, params = []) {
  await db.client.query('SAVEPOINT m15');
  try {
    await db.client.query(sql, params);
    await db.client.query('RELEASE SAVEPOINT m15');
    return null;
  } catch (error) {
    await db.client.query('ROLLBACK TO SAVEPOINT m15');
    return error.code;
  }
}

async function columns(table) {
  const { rows } = await db.client.query(
    'SELECT column_name FROM information_schema.columns WHERE table_name = $1', [table],
  );
  return rows.map((r) => r.column_name);
}

beforeAll(async () => {
  db = await openTestTransaction();
});

afterAll(async () => {
  await db.rollback();
});

describe('migrasi 15', () => {
  test.each(['students', 'lecturers', 'admins'])('%s punya kolom profil', async (table) => {
    expect(await columns(table)).toEqual(expect.arrayContaining(['gender', 'bio', 'email', 'phone']));
  });

  test('lecturers punya kolom gelar', async () => {
    expect(await columns('lecturers')).toEqual(expect.arrayContaining(['academic_title_prefix', 'academic_title_suffix']));
  });

  test('gender di luar L/P ditolak', async () => {
    const id = await createUser(db, { identifier: `M15S${suffix}`, role: 'student', fullName: 'Mhs M15' });
    expect(await errorCode("UPDATE students SET gender = 'X' WHERE user_id = $1", [id])).toBe('23514');
    expect(await errorCode("UPDATE students SET gender = 'P' WHERE user_id = $1", [id])).toBeNull();
  });

  test('indeks audit tersedia', async () => {
    const { rows } = await db.client.query(
      "SELECT indexname FROM pg_indexes WHERE tablename = 'audit_logs'",
    );
    expect(rows.map((r) => r.indexname)).toEqual(expect.arrayContaining(['idx_audit_action_time', 'idx_audit_ip_time']));
  });
});
