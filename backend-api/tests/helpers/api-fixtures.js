/**
 * Pembuat data uji untuk test HTTP (supertest) di atas transaksi `openTestTransaction`.
 */
const request = require('supertest');
const { hashPassword } = require('../../src/utils/password');

const API = '/api/v1';
const DEFAULT_PASSWORD = 'Rahasia123';

/** Buat user + profil sesuai role. `db` = objek dari openTestTransaction. Mengembalikan id user. */
async function createUser(db, {
  identifier, role, fullName, password = DEFAULT_PASSWORD, gpa = 0, studyProgramCode = null, mustChangePassword = false,
}) {
  const hash = await hashPassword(password);
  const id = (await db.client.query(
    `INSERT INTO users (identifier, role, password_hash, must_change_password)
     VALUES ($1, $2, $3, $4) RETURNING id`,
    [identifier, role, hash, mustChangePassword],
  )).rows[0].id;
  if (role === 'student') {
    await db.client.query(
      `INSERT INTO students (user_id, full_name, gpa, study_program_id)
       VALUES ($1, $2, $3, (SELECT id FROM study_programs WHERE code = $4))`,
      [id, fullName, gpa, studyProgramCode],
    );
  } else if (role === 'lecturer') {
    await db.client.query('INSERT INTO lecturers (user_id, full_name) VALUES ($1, $2)', [id, fullName]);
  } else {
    await db.client.query('INSERT INTO admins (user_id, full_name) VALUES ($1, $2)', [id, fullName]);
  }
  return id;
}

/** Login lewat API dan kembalikan token (gagal → lempar error dengan status). */
async function tokenFor(app, identifier, password = DEFAULT_PASSWORD) {
  const response = await request(app).post(`${API}/auth/login`).send({ identifier, password });
  if (response.status !== 200) throw new Error(`Login ${identifier} gagal: ${response.status}`);
  return response.body.data.token;
}

const auth = (token) => ({ Authorization: `Bearer ${token}` });

module.exports = { API, DEFAULT_PASSWORD, createUser, tokenFor, auth };
