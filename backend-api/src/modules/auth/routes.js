const express = require('express');
const controller = require('./controller');
const { authenticate, requirePasswordChanged } = require('../../middlewares/authenticate');
const { loginRateLimit } = require('../../middlewares/loginRateLimit');
const multer = require('multer');

const router = express.Router();

const faceUpload = multer({
  storage: multer.memoryStorage(),
  limits: { fileSize: 2 * 1024 * 1024 },
  fileFilter: (req, file, callback) => callback(null, ['image/jpeg', 'image/png'].includes(file.mimetype)),
});

// Foto profil: JPEG/PNG maks 2 MB, isi file dicek ulang di server (utils/profilePhoto.js).
const photoUpload = multer({
  storage: multer.memoryStorage(),
  limits: { fileSize: 2 * 1024 * 1024, files: 1 },
});

router.post('/auth/login', loginRateLimit, controller.login);
router.post('/auth/forgot-password', controller.forgotPassword);

router.post('/auth/logout', authenticate, controller.logout);
router.post('/auth/change-password', authenticate, controller.changePassword);

router.get('/me', authenticate, controller.getMe);
router.put('/me/photo', authenticate, requirePasswordChanged, photoUpload.single('photo'), controller.updatePhoto);
router.get('/me/photo', authenticate, requirePasswordChanged, controller.getPhoto);
router.delete('/me/photo', authenticate, requirePasswordChanged, controller.deletePhoto);
router.get('/me/password-histories', authenticate, requirePasswordChanged, controller.getPasswordHistories);
router.post('/auth/biometric/enable', authenticate, requirePasswordChanged, controller.enableBiometric);
router.delete('/auth/biometric', authenticate, requirePasswordChanged, controller.disableBiometric);
router.post('/auth/biometric/login', controller.biometricLogin);
router.post('/auth/face/enroll', authenticate, requirePasswordChanged, faceUpload.array('selfies', 5), controller.enrollFace);
router.get('/auth/face/status', controller.getFaceStatus);
router.post('/auth/face/challenge', controller.createFaceChallenge);
router.post(
  '/auth/face/verify',
  faceUpload.fields([{ name: 'selfie', maxCount: 1 }, { name: 'selfieTurn', maxCount: 1 }]),
  controller.verifyFace,
);
router.delete('/auth/face', authenticate, requirePasswordChanged, controller.disableFace);

module.exports = router;
