const crypto = require('crypto');
const fs = require('fs/promises');
const path = require('path');
const jwt = require('jsonwebtoken');
const { query } = require('../../config/db');
const { hashPassword, verifyPassword, validatePasswordPolicy } = require('../../utils/password');
const { summaryOf } = require('../grades/academic-record');
const { activePositions } = require('../grades/kaprodi.service');
const { writeAudit } = require('../../utils/audit');
const { publicError } = require('../../middlewares/authenticate');
const { processProfilePhoto } = require('../../utils/profilePhoto');

// Foto profil disimpan di luar folder publik dengan nama acak; hanya pemilik yang bisa mengambilnya.
const PROFILE_PHOTO_DIR = path.resolve(__dirname, '../../../uploads/profile-photos');
const PHOTO_FILENAME_PATTERN = /^[0-9a-f-]{36}\.jpg$/;

// Cakupan admin (jurusan / prodi) untuk menu aplikasi; butuh LEFT JOIN study_programs asp.
const ADMIN_SCOPE_COLUMNS = 'a.scope AS admin_scope, asp.id AS admin_program_id, asp.code AS admin_program_code, asp.name AS admin_program_name';

async function findUserWithProfile(identifier) {
  const result = await query(
    `SELECT u.id, u.identifier, u.role, u.password_hash, u.must_change_password, u.is_active,
            s.full_name, sp.name AS study_program, l.full_name AS lecturer_name, a.full_name AS admin_name,
            ${ADMIN_SCOPE_COLUMNS}
     FROM users u
     LEFT JOIN students s ON s.user_id = u.id
     LEFT JOIN study_programs sp ON sp.id = s.study_program_id
     LEFT JOIN lecturers l ON l.user_id = u.id
     LEFT JOIN admins a ON a.user_id = u.id
     LEFT JOIN study_programs asp ON asp.id = a.study_program_id
     WHERE u.identifier = $1`,
    [identifier],
  );
  return result.rows[0] || null;
}

/** Mahasiswa: IPK & total SKS dihitung dari nilai yang disahkan (Fase 3). */
async function withAcademicSummary(user) {
  // Dosen: jabatan aktif (mis. kaprodi) untuk menu Pengesahan Nilai.
  if (user.role === 'lecturer') return { ...user, positions: await activePositions(user.id) };
  if (user.role !== 'student') return user;
  return { ...user, ...(await summaryOf(user.id)) };
}

function buildUser(user) {
  const names = { student: user.full_name, lecturer: user.lecturer_name, admin: user.admin_name };
  const name = names[user.role] ?? null;
  const base = {
    id: user.id,
    identifier: user.identifier,
    role: user.role,
    name,
    mustChangePassword: user.must_change_password,
  };
  // Fase 4B: field profil diperluas hanya ada di /me (bukan di respons login).
  if ('gender' in user) {
    Object.assign(base, { gender: user.gender, bio: user.bio, email: user.email, phone: user.phone });
    if (user.role === 'lecturer') {
      Object.assign(base, { academicTitlePrefix: user.academic_title_prefix, academicTitleSuffix: user.academic_title_suffix });
    }
  }
  if (user.role === 'student') {
    return { ...base, nim: user.identifier, gpa: null, studyProgram: user.study_program ?? null };
  }
  if (user.role === 'admin') {
    if (user.admin_scope === undefined) return base;
    const studyProgram = user.admin_program_id
      ? { id: user.admin_program_id, code: user.admin_program_code, name: user.admin_program_name }
      : null;
    return { ...base, adminScope: { scope: user.admin_scope, studyProgram } };
  }
  return { ...base, nip: user.identifier };
}

async function login({ identifier, password, ipAddress }) {
  let validUser = null;
  const user = await findUserWithProfile(identifier);

  if (user?.is_active) {
    validUser = (await verifyPassword(user.password_hash, password)) ? user : null;
  } else {
    await hashPassword('dummy-password-for-timing-protection-123');
  }

  if (!validUser) {
    // Alasan hanya untuk audit/peringatan admin; respons ke klien tetap generik.
    const reason = !user ? 'unknown' : user.is_active ? 'password' : 'inactive';
    await writeAudit({ action: 'LOGIN_FAILED', ipAddress, metadata: { identifier, reason } });
    throw publicError(401, 'INVALID_CREDENTIALS', 'NIM/NIP atau password salah.');
  }

  const jti = crypto.randomUUID();
  const expiresAt = new Date(Date.now() + 30 * 60 * 1000);
  await query(
    'INSERT INTO sessions (id, user_id, expires_at) VALUES ($1, $2, $3)',
    [jti, validUser.id, expiresAt.toISOString()],
  );

  const token = jwt.sign(
    { sub: validUser.id, role: validUser.role, jti },
    process.env.JWT_SECRET,
    { algorithm: 'HS256', expiresIn: '30m' },
  );

  await writeAudit({ userId: validUser.id, action: 'LOGIN_SUCCESS', ipAddress });
  return { token, expiresAt: expiresAt.toISOString(), user: await withAcademicSummary(buildUser(validUser)) };
}

async function logout(userId, jti, ipAddress) {
  await query('UPDATE sessions SET revoked_at = now() WHERE id = $1 AND user_id = $2', [jti, userId]);
  await writeAudit({ userId, action: 'LOGOUT', ipAddress });
}

async function changePassword({ userId, identifier, currentPassword, newPassword, confirmPassword, ipAddress }) {
  if (newPassword !== confirmPassword) {
    throw publicError(400, 'VALIDATION_ERROR', 'Konfirmasi password tidak sama.', [{ field: 'confirmPassword', message: 'Konfirmasi password tidak sama.' }]);
  }

  const userResult = await query('SELECT password_hash FROM users WHERE id = $1', [userId]);
  const currentHash = userResult.rows[0]?.password_hash;
  if (!currentHash || !(await verifyPassword(currentHash, currentPassword))) {
    throw publicError(400, 'VALIDATION_ERROR', 'Password lama salah.', [{ field: 'currentPassword', message: 'Password lama salah.' }]);
  }

  const policyDetails = validatePasswordPolicy(newPassword, identifier, currentPassword);
  if (policyDetails.length) {
    throw publicError(400, 'VALIDATION_ERROR', 'Password baru tidak memenuhi kebijakan.', policyDetails);
  }

  const passwordHash = await hashPassword(newPassword);
  const { pool } = require('../../config/db');
  const client = await pool.connect();
  try {
    await client.query('BEGIN');
    const statusBefore = await client.query('SELECT must_change_password FROM users WHERE id = $1', [userId]);
    const changeType = statusBefore.rows[0]?.must_change_password ? 'forced_change' : 'self_change';
    await client.query('UPDATE users SET password_hash = $1, must_change_password = false, updated_at = now() WHERE id = $2', [passwordHash, userId]);
    await client.query('UPDATE sessions SET revoked_at = now() WHERE user_id = $1 AND revoked_at IS NULL', [userId]);
    await client.query('UPDATE biometric_credentials SET revoked_at = now() WHERE user_id = $1 AND revoked_at IS NULL', [userId]);
    // Data wajah ikut dicabut: bila password pernah bocor, wajah yang didaftarkan penyerang tidak tetap berlaku.
    await client.query('UPDATE face_credentials SET revoked_at = now(), updated_at = now() WHERE user_id = $1 AND revoked_at IS NULL', [userId]);
    await client.query('INSERT INTO password_histories (user_id, change_type) VALUES ($1, $2)', [userId, changeType]);

    await client.query(
      `INSERT INTO audit_logs (user_id, action, ip_address, metadata)
       VALUES ($1, 'PASSWORD_CHANGED', $2, '{}'::jsonb)`,
      [userId, ipAddress],
    );
    await client.query('COMMIT');
  } catch (error) {
    await client.query('ROLLBACK');
    throw error;
  } finally {
    client.release();
  }

  return null;
}

async function forgotPassword(identifier, ipAddress) {
  const result = await query('SELECT id FROM users WHERE identifier = $1', [identifier]);
  if (result.rows[0]) {
    await query("INSERT INTO password_reset_requests (user_id, status) VALUES ($1, 'pending')", [result.rows[0].id]);
  }
  await writeAudit({ userId: result.rows[0]?.id || null, action: 'PASSWORD_RESET_REQUESTED', ipAddress, metadata: { identifier } });
  return null;
}

async function getProfile(userId, deviceId) {
  const result = await query(
    `SELECT u.id, u.identifier, u.role, u.must_change_password, u.photo_filename, u.photo_updated_at,
            s.full_name, sp.name AS study_program,
            l.full_name AS lecturer_name, a.full_name AS admin_name, ${ADMIN_SCOPE_COLUMNS},
            COALESCE(s.gender, l.gender, a.gender) AS gender, COALESCE(s.bio, l.bio, a.bio) AS bio,
            COALESCE(s.email, l.email, a.email) AS email, COALESCE(s.phone, l.phone, a.phone) AS phone,
            l.academic_title_prefix, l.academic_title_suffix
     FROM users u
     LEFT JOIN students s ON s.user_id = u.id
     LEFT JOIN study_programs sp ON sp.id = s.study_program_id
     LEFT JOIN lecturers l ON l.user_id = u.id
     LEFT JOIN admins a ON a.user_id = u.id
     LEFT JOIN study_programs asp ON asp.id = a.study_program_id
     WHERE u.id = $1`,
    [userId],
  );
  if (!result.rows[0]) throw publicError(404, 'NOT_FOUND', 'Data tidak ditemukan.');

  const user = result.rows[0];
  const profile = await withAcademicSummary(buildUser(user));
  let biometricEnabled = false;
  if (deviceId) {
    const biometric = await query(
      `SELECT 1 FROM biometric_credentials
       WHERE user_id = $1 AND device_id = $2 AND revoked_at IS NULL AND expires_at > now() LIMIT 1`,
      [userId, deviceId],
    );
    biometricEnabled = biometric.rowCount > 0;
  }
  // Status data wajah Face kamera (tidak terikat perangkat) untuk ditampilkan di Profil.
  const face = await query(
    'SELECT 1 FROM face_credentials WHERE user_id = $1 AND revoked_at IS NULL LIMIT 1',
    [userId],
  );
  const faceEnrolled = face.rowCount > 0;
  return {
    ...profile,
    biometricEnabled,
    faceEnrolled,
    hasPhoto: Boolean(user.photo_filename),
    photoUpdatedAt: user.photo_updated_at ? new Date(user.photo_updated_at).toISOString() : null,
  };
}

function photoPath(filename) {
  // Pertahanan berlapis: hanya nama yang dibuat server sendiri yang boleh dibaca/dihapus.
  return PHOTO_FILENAME_PATTERN.test(filename) ? path.join(PROFILE_PHOTO_DIR, filename) : null;
}

async function removePhotoFile(filename) {
  const target = filename && photoPath(filename);
  if (target) await fs.rm(target, { force: true });
}

async function updateProfilePhoto(userId, buffer, ipAddress) {
  const processed = await processProfilePhoto(buffer);
  const previous = await query('SELECT photo_filename FROM users WHERE id = $1', [userId]);
  const filename = `${crypto.randomUUID()}.jpg`;
  await fs.mkdir(PROFILE_PHOTO_DIR, { recursive: true });
  await fs.writeFile(path.join(PROFILE_PHOTO_DIR, filename), processed);
  let updated;
  try {
    updated = await query(
      'UPDATE users SET photo_filename = $1, photo_updated_at = now(), updated_at = now() WHERE id = $2 RETURNING photo_updated_at',
      [filename, userId],
    );
  } catch (error) {
    await removePhotoFile(filename);
    throw error;
  }
  // File lama baru dihapus setelah database menunjuk ke file baru.
  await removePhotoFile(previous.rows[0]?.photo_filename);
  await writeAudit({ userId, action: 'PROFILE_PHOTO_UPDATED', ipAddress });
  return { hasPhoto: true, photoUpdatedAt: new Date(updated.rows[0].photo_updated_at).toISOString() };
}

async function getProfilePhoto(userId) {
  const result = await query('SELECT photo_filename FROM users WHERE id = $1', [userId]);
  const target = result.rows[0]?.photo_filename && photoPath(result.rows[0].photo_filename);
  if (!target) throw publicError(404, 'NOT_FOUND', 'Foto profil tidak ditemukan.');
  try {
    return await fs.readFile(target);
  } catch (_) {
    throw publicError(404, 'NOT_FOUND', 'Foto profil tidak ditemukan.');
  }
}

async function deleteProfilePhoto(userId, ipAddress) {
  const previous = await query('SELECT photo_filename FROM users WHERE id = $1', [userId]);
  const filename = previous.rows[0]?.photo_filename;
  if (filename) {
    await query('UPDATE users SET photo_filename = NULL, photo_updated_at = NULL, updated_at = now() WHERE id = $1', [userId]);
    await removePhotoFile(filename);
    await writeAudit({ userId, action: 'PROFILE_PHOTO_DELETED', ipAddress });
  }
  return { hasPhoto: false, photoUpdatedAt: null };
}

async function getPasswordHistories(userId) {
  const result = await query(
    'SELECT changed_at, change_type FROM password_histories WHERE user_id = $1 ORDER BY changed_at DESC',
    [userId],
  );
  return result.rows.map((row) => ({ changedAt: row.changed_at, type: row.change_type }));
}

async function enableBiometric({ userId, deviceId, ipAddress }) {
  const token = crypto.randomBytes(32).toString('base64url');
  const tokenHash = crypto.createHash('sha256').update(token).digest('hex');
  const expiresAt = new Date(Date.now() + 30 * 24 * 60 * 60 * 1000);

  await query(
    `UPDATE biometric_credentials SET revoked_at = now()
     WHERE user_id = $1 AND device_id = $2 AND revoked_at IS NULL`,
    [userId, deviceId],
  );
  await query(
    `INSERT INTO biometric_credentials (user_id, device_id, token_hash, expires_at)
     VALUES ($1, $2, $3, $4)`,
    [userId, deviceId, tokenHash, expiresAt.toISOString()],
  );
  await writeAudit({
    userId,
    action: 'BIOMETRIC_ENABLED',
    ipAddress,
    metadata: { deviceId },
  });
  return { token, expiresAt: expiresAt.toISOString() };
}

async function disableBiometric({ userId, deviceId, ipAddress }) {
  await query(
    `UPDATE biometric_credentials SET revoked_at = now()
     WHERE user_id = $1 AND device_id = $2 AND revoked_at IS NULL`,
    [userId, deviceId],
  );
  await writeAudit({
    userId,
    action: 'BIOMETRIC_DISABLED',
    ipAddress,
    metadata: { deviceId },
  });
  return null;
}

function timingSafeTokenMatch(expectedHash, candidateHash) {
  const expected = Buffer.from(expectedHash, 'hex');
  const candidate = Buffer.from(candidateHash, 'hex');
  return expected.length === candidate.length && crypto.timingSafeEqual(expected, candidate);
}

async function createSessionAndToken(validUser, ipAddress) {
  const jti = crypto.randomUUID();
  const expiresAt = new Date(Date.now() + 30 * 60 * 1000);
  await query(
    'INSERT INTO sessions (id, user_id, expires_at) VALUES ($1, $2, $3)',
    [jti, validUser.id, expiresAt.toISOString()],
  );
  const token = jwt.sign(
    { sub: validUser.id, role: validUser.role, jti },
    process.env.JWT_SECRET,
    { algorithm: 'HS256', expiresIn: '30m' },
  );
  await writeAudit({ userId: validUser.id, action: 'BIOMETRIC_LOGIN', ipAddress });
  return { token, expiresAt: expiresAt.toISOString(), user: await withAcademicSummary(buildUser(validUser)) };
}

async function biometricLogin({ identifier, deviceId, token, ipAddress }) {
  const result = await query(
    `SELECT u.id, u.identifier, u.role, u.must_change_password, u.is_active,
            s.full_name, sp.name AS study_program, l.full_name AS lecturer_name, a.full_name AS admin_name,
            bc.id AS biometric_id, bc.token_hash, bc.expires_at, bc.revoked_at
     FROM users u
     LEFT JOIN students s ON s.user_id = u.id
     LEFT JOIN study_programs sp ON sp.id = s.study_program_id
     LEFT JOIN lecturers l ON l.user_id = u.id
     LEFT JOIN admins a ON a.user_id = u.id
     JOIN biometric_credentials bc ON bc.user_id = u.id AND bc.device_id = $2
     WHERE u.identifier = $1
     ORDER BY bc.created_at DESC
     LIMIT 1`,
    [identifier, deviceId],
  );

  const credential = result.rows[0];
  const candidateHash = crypto.createHash('sha256').update(token).digest('hex');
  const valid = credential
    && credential.is_active
    && !credential.revoked_at
    && new Date(credential.expires_at) > new Date()
    && timingSafeTokenMatch(credential.token_hash, candidateHash);

  if (!valid) {
    await writeAudit({ action: 'BIOMETRIC_LOGIN_FAILED', ipAddress, metadata: { identifier } });
    throw publicError(401, 'BIOMETRIC_INVALID', 'Kredensial wajah tidak berlaku. Gunakan password.');
  }

  await query(
    'UPDATE biometric_credentials SET last_used_at = now() WHERE id = $1',
    [credential.biometric_id],
  );
  return createSessionAndToken(credential, ipAddress);
}

// Tantangan liveness disimpan di memori proses (cukup untuk MVP satu instance), sekali pakai.
const FACE_CHALLENGE_TTL_MS = 60 * 1000;
const FACE_CHALLENGE_MAX = 1000;
const faceChallenges = new Map();

function purgeFaceChallenges(now) {
  for (const [id, challenge] of faceChallenges) {
    if (challenge.expiresAt <= now) faceChallenges.delete(id);
  }
  // Batasi jumlah agar memori tidak membengkak; buang yang paling lama.
  while (faceChallenges.size >= FACE_CHALLENGE_MAX) {
    faceChallenges.delete(faceChallenges.keys().next().value);
  }
}

function createFaceChallenge() {
  const now = Date.now();
  purgeFaceChallenges(now);
  const challengeId = crypto.randomUUID();
  const direction = crypto.randomInt(2) === 0 ? 'left' : 'right';
  faceChallenges.set(challengeId, { direction, expiresAt: now + FACE_CHALLENGE_TTL_MS });
  return { challengeId, direction, expiresInSeconds: FACE_CHALLENGE_TTL_MS / 1000 };
}

function consumeFaceChallenge(challengeId) {
  const challenge = faceChallenges.get(challengeId);
  faceChallenges.delete(challengeId);
  if (!challenge || challenge.expiresAt <= Date.now()) {
    throw publicError(401, 'FACE_CHALLENGE_INVALID', 'Waktu verifikasi habis. Ulangi dengan instruksi baru.');
  }
  return challenge.direction;
}

const faceServiceUrl = () => process.env.FACE_SERVICE_URL || 'http://127.0.0.1:8001';

// Cek cepat apakah face service lokal online (model termuat); dipakai UI untuk menampilkan fitur wajah.
async function getFaceServiceStatus() {
  try {
    const response = await fetch(`${faceServiceUrl()}/health`, { signal: AbortSignal.timeout(2000) });
    return { available: response.ok };
  } catch (_) {
    return { available: false };
  }
}

async function callFaceService(path, files, fields = {}) {
  const form = new FormData();
  for (const [index, { field, buffer }] of files.entries()) {
    form.append(field, new Blob([buffer], { type: 'image/jpeg' }), `selfie-${index}.jpg`);
  }
  for (const [key, value] of Object.entries(fields)) form.append(key, value);
  let response;
  try {
    response = await fetch(`${faceServiceUrl()}${path}`, {
      method: 'POST',
      body: form,
    });
  } catch (_) {
    throw publicError(503, 'FACE_SERVICE_UNAVAILABLE', 'Layanan pengenalan wajah sedang tidak tersedia. Silakan coba lagi atau gunakan password.');
  }
  if (!response.ok) {
    const payload = await response.json().catch(() => ({}));
    if (response.status >= 500) {
      throw publicError(503, 'FACE_SERVICE_UNAVAILABLE', 'Layanan pengenalan wajah sedang mengalami gangguan. Silakan coba lagi atau gunakan password.');
    }
    throw publicError(400, 'FACE_RECOGNITION_FAILED', payload.detail || 'Wajah tidak dapat diproses.');
  }
  return response.json();
}

async function enrollFace(userId, selfieBuffers, ipAddress) {
  if (!Array.isArray(selfieBuffers) || selfieBuffers.length !== 5) {
    throw publicError(400, 'VALIDATION_ERROR', 'Lima sampel wajah wajib dikirim.');
  }
  const result = await callFaceService('/enroll', selfieBuffers.map((buffer) => ({ field: 'selfies', buffer })));
  const embedding = Buffer.from(result.embedding, 'hex');
  await query(
    `UPDATE face_credentials SET revoked_at = now()
     WHERE user_id = $1 AND revoked_at IS NULL`,
    [userId],
  );
  await query(
    `INSERT INTO face_credentials (user_id, embedding, model_version)
     VALUES ($1, $2, $3)`,
    [userId, embedding, result.modelVersion],
  );
  await writeAudit({ userId, action: 'FACE_ENROLLED', ipAddress, metadata: { modelVersion: result.modelVersion } });
  return { enrolled: true, modelVersion: result.modelVersion };
}

async function disableFace(userId, ipAddress) {
  await query('UPDATE face_credentials SET revoked_at = now(), updated_at = now() WHERE user_id = $1 AND revoked_at IS NULL', [userId]);
  await writeAudit({ userId, action: 'FACE_DISABLED', ipAddress });
  return null;
}

function compareFace(embedding, direction, selfie, selfieTurn) {
  return callFaceService(
    '/verify',
    [{ field: 'file', buffer: selfie }, { field: 'turn_file', buffer: selfieTurn }],
    { embedding: Buffer.from(embedding).toString('hex'), direction },
  );
}

/**
 * Verifikasi wajah + liveness untuk pengguna yang SUDAH login (mis. presensi).
 * Embedding diambil dari userId sesi, bukan dari isi permintaan.
 */
async function matchFaceForUser(userId, challengeId, selfie, selfieTurn) {
  const direction = consumeFaceChallenge(challengeId);
  const credential = await query(
    `SELECT embedding, model_version FROM face_credentials
     WHERE user_id = $1 AND revoked_at IS NULL ORDER BY created_at DESC LIMIT 1`,
    [userId],
  );
  if (!credential.rows[0]) throw publicError(400, 'FACE_NOT_ENROLLED', 'Wajah belum didaftarkan. Daftarkan wajah di menu Profil.');
  const result = await compareFace(credential.rows[0].embedding, direction, selfie, selfieTurn);
  if (!result.verified) throw publicError(401, 'FACE_INVALID', 'Wajah tidak cocok dengan akun ini.');
  if (!result.liveness) {
    throw publicError(401, 'FACE_LIVENESS_FAILED', 'Gerakan kepala tidak sesuai instruksi. Ulangi dengan instruksi baru.');
  }
  return { modelVersion: credential.rows[0].model_version };
}

async function verifyFace({ identifier, challengeId, selfie, selfieTurn, ipAddress }) {
  // Tantangan dihabiskan lebih dulu agar tidak bisa dipakai ulang, apa pun hasilnya.
  const direction = consumeFaceChallenge(challengeId);
  const credential = await query(
    `SELECT u.id, u.identifier, u.role, u.must_change_password, u.is_active,
            s.full_name, sp.name AS study_program, l.full_name AS lecturer_name, a.full_name AS admin_name,
            fc.embedding, fc.model_version
     FROM users u
     LEFT JOIN students s ON s.user_id = u.id
     LEFT JOIN study_programs sp ON sp.id = s.study_program_id
     LEFT JOIN lecturers l ON l.user_id = u.id
     LEFT JOIN admins a ON a.user_id = u.id
     JOIN face_credentials fc ON fc.user_id = u.id AND fc.revoked_at IS NULL
     WHERE u.identifier = $1 AND u.is_active = true
     ORDER BY fc.created_at DESC LIMIT 1`,
    [identifier],
  );

  const user = credential.rows[0];
  if (!user) {
    await writeAudit({ action: 'FACE_LOGIN_FAILED', ipAddress, metadata: { identifier } });
    throw publicError(401, 'FACE_INVALID', 'Wajah tidak dikenali. Gunakan password.');
  }

  const result = await compareFace(user.embedding, direction, selfie, selfieTurn);
  if (!result.verified) {
    await writeAudit({ userId: user.id, action: 'FACE_LOGIN_FAILED', ipAddress });
    throw publicError(401, 'FACE_INVALID', 'Wajah tidak dikenali. Gunakan password.');
  }
  if (!result.liveness) {
    await writeAudit({ userId: user.id, action: 'FACE_LIVENESS_FAILED', ipAddress, metadata: { direction } });
    throw publicError(401, 'FACE_LIVENESS_FAILED', 'Gerakan kepala tidak sesuai instruksi. Ulangi dengan instruksi baru.');
  }

  await writeAudit({ userId: user.id, action: 'FACE_LOGIN', ipAddress, metadata: { modelVersion: user.model_version } });
  return createSessionAndToken(user, ipAddress);
}

module.exports = {
  matchFaceForUser,
  login,
  logout,
  changePassword,
  forgotPassword,
  getProfile,
  updateProfilePhoto,
  getProfilePhoto,
  deleteProfilePhoto,
  getPasswordHistories,
  enableBiometric,
  disableBiometric,
  biometricLogin,
  enrollFace,
  disableFace,
  createFaceChallenge,
  getFaceServiceStatus,
  verifyFace,
};
