/**
 * Pencarian prodi untuk script CLI (kode atau nama persis).
 */
const { openTestTransaction } = require('../helpers/test-db');
const { findStudyProgramId } = require('../../scripts/lib/studyProgramLookup');

let db;
beforeAll(async () => { db = await openTestTransaction(); });
afterAll(async () => { if (db) await db.rollback(); });

it('menemukan prodi lewat kode maupun nama', async () => {
  const expected = (await db.client.query("SELECT id FROM study_programs WHERE code = 'TRPL'")).rows[0].id;
  await expect(findStudyProgramId(db.client, 'TRPL')).resolves.toBe(expected);
  await expect(findStudyProgramId(db.client, 'Teknologi Rekayasa Perangkat Lunak')).resolves.toBe(expected);
});

it('mengembalikan null bila tidak cocok persis', async () => {
  await expect(findStudyProgramId(db.client, 'trpl')).resolves.toBeNull();
  await expect(findStudyProgramId(db.client, 'Manajemen Informatik')).resolves.toBeNull();
});
