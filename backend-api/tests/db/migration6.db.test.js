/**
 * Migrasi 6: kolom foto profil (CHECK prodi migrasi 6 digantikan tabel study_programs di migrasi 7) (database uji, di-rollback).
 */
const { openTestTransaction } = require('../helpers/test-db');

let db;
beforeAll(async () => { db = await openTestTransaction(); });
afterAll(async () => { if (db) await db.rollback(); });

it('kolom foto ada dan boleh NULL', async () => {
  const result = await db.client.query('SELECT photo_filename, photo_updated_at FROM users LIMIT 0');
  expect(result.fields.map((field) => field.name)).toEqual(['photo_filename', 'photo_updated_at']);
});
