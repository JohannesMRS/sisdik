const {
  loginSchema,
  changePasswordSchema,
  forgotPasswordSchema,
  biometricEnableSchema,
  biometricDisableSchema,
  biometricLoginSchema,
  faceVerifySchema,
} = require('./schema');
const service = require('./service');
const { publicError } = require('../../middlewares/authenticate');

function validate(schema, body) {
  const parsed = schema.safeParse(body);
  if (!parsed.success) {
    const details = parsed.error.issues.map((issue) => ({
      field: issue.path.join('.'),
      message: issue.message,
    }));
    throw publicError(400, 'VALIDATION_ERROR', 'Data permintaan tidak valid.', details);
  }
  return parsed.data;
}

async function login(req, res, next) {
  try {
    const body = validate(loginSchema, req.body);
    const data = await service.login({ ...body, ipAddress: req.ip });
    res.json({ data });
  } catch (error) { next(error); }
}

async function logout(req, res, next) {
  try {
    await service.logout(req.user.id, req.user.jti, req.ip);
    res.json({ data: null });
  } catch (error) { next(error); }
}

async function changePassword(req, res, next) {
  try {
    const body = validate(changePasswordSchema, req.body);
    await service.changePassword({
      userId: req.user.id,
      identifier: req.user.identifier,
      ...body,
      ipAddress: req.ip,
    });
    res.json({ data: null });
  } catch (error) { next(error); }
}

async function forgotPassword(req, res, next) {
  try {
    const body = validate(forgotPasswordSchema, req.body);
    await service.forgotPassword(body.identifier, req.ip);
    res.json({ data: {} });
  } catch (error) { next(error); }
}

async function updatePhoto(req, res, next) {
  try {
    if (!req.file) throw publicError(400, 'VALIDATION_ERROR', 'Foto wajib dipilih.', [{ field: 'photo', message: 'Foto wajib dipilih.' }]);
    res.json({ data: await service.updateProfilePhoto(req.user.id, req.file.buffer, req.ip) });
  } catch (error) {
    if (error.code === 'LIMIT_FILE_SIZE') return next(publicError(413, 'FILE_TOO_LARGE', 'Ukuran foto maksimal 2 MB.'));
    next(error);
  }
}

async function getPhoto(req, res, next) {
  try {
    const photo = await service.getProfilePhoto(req.user.id);
    res.setHeader('Content-Type', 'image/jpeg');
    res.setHeader('Cache-Control', 'private, no-store');
    res.send(photo);
  } catch (error) { next(error); }
}

async function deletePhoto(req, res, next) {
  try {
    res.json({ data: await service.deleteProfilePhoto(req.user.id, req.ip) });
  } catch (error) { next(error); }
}

async function getMe(req, res, next) {
  try {
    const data = await service.getProfile(req.user.id, req.query.deviceId);
    res.json({ data });
  } catch (error) { next(error); }
}

async function getPasswordHistories(req, res, next) {
  try {
    const data = await service.getPasswordHistories(req.user.id);
    res.json({ data });
  } catch (error) { next(error); }
}

async function enableBiometric(req, res, next) {
  try {
    const body = validate(biometricEnableSchema, req.body);
    const data = await service.enableBiometric({
      userId: req.user.id,
      deviceId: body.deviceId,
      ipAddress: req.ip,
    });
    res.json({ data });
  } catch (error) { next(error); }
}

async function disableBiometric(req, res, next) {
  try {
    const body = validate(biometricDisableSchema, req.body);
    await service.disableBiometric({
      userId: req.user.id,
      deviceId: body.deviceId,
      ipAddress: req.ip,
    });
    res.json({ data: null });
  } catch (error) { next(error); }
}

async function biometricLogin(req, res, next) {
  try {
    const body = validate(biometricLoginSchema, req.body);
    const data = await service.biometricLogin({ ...body, ipAddress: req.ip });
    res.json({ data });
  } catch (error) { next(error); }
}

async function enrollFace(req, res, next) {
  try {
    if (!req.files || req.files.length !== 5) {
      throw publicError(400, 'VALIDATION_ERROR', 'Lima sampel wajah wajib dikirim.');
    }
    const totalBytes = req.files.reduce((total, file) => total + file.size, 0);
    if (totalBytes > 10 * 1024 * 1024) {
      throw publicError(413, 'FILE_TOO_LARGE', 'Total ukuran lima sampel wajah maksimal 10 MB.');
    }
    const data = await service.enrollFace(req.user.id, req.files.map((file) => file.buffer), req.ip);
    res.status(201).json({ data });
  } catch (error) {
    if (error.code === 'LIMIT_FILE_SIZE') return next(publicError(413, 'FILE_TOO_LARGE', 'Ukuran selfie maksimal 2 MB.'));
    next(error);
  }
}

async function getFaceStatus(req, res, next) {
  try {
    res.json({ data: await service.getFaceServiceStatus() });
  } catch (error) { next(error); }
}

function createFaceChallenge(req, res) {
  res.status(201).json({ data: service.createFaceChallenge() });
}

async function verifyFace(req, res, next) {
  try {
    const selfie = req.files?.selfie?.[0];
    const selfieTurn = req.files?.selfieTurn?.[0];
    if (!selfie || !selfieTurn) {
      throw publicError(400, 'VALIDATION_ERROR', 'Foto wajah lurus dan foto menoleh wajib dikirim.');
    }
    const body = validate(faceVerifySchema, req.body);
    const data = await service.verifyFace({
      identifier: body.identifier,
      challengeId: body.challengeId,
      selfie: selfie.buffer,
      selfieTurn: selfieTurn.buffer,
      ipAddress: req.ip,
    });
    res.json({ data });
  } catch (error) {
    if (error.code === 'LIMIT_FILE_SIZE') return next(publicError(413, 'FILE_TOO_LARGE', 'Ukuran selfie maksimal 2 MB.'));
    next(error);
  }
}

async function disableFace(req, res, next) {
  try {
    await service.disableFace(req.user.id, req.ip);
    res.json({ data: null });
  } catch (error) { next(error); }
}

module.exports = {
  login,
  logout,
  changePassword,
  forgotPassword,
  getMe,
  updatePhoto,
  getPhoto,
  deletePhoto,
  getPasswordHistories,
  enableBiometric,
  disableBiometric,
  biometricLogin,
  enrollFace,
  createFaceChallenge,
  getFaceStatus,
  verifyFace,
  disableFace,
};
