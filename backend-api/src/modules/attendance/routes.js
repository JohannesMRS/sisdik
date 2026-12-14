const express = require('express');
const multer = require('multer');
const { authenticate, requireRole, requirePasswordChanged } = require('../../middlewares/authenticate');
const controller = require('./controller');

const router = express.Router();
const lecturerGuard = [authenticate, requireRole('lecturer'), requirePasswordChanged];
const studentGuard = [authenticate, requireRole('student'), requirePasswordChanged];

// Selfie presensi: sama dengan login wajah — JPEG/PNG maks 2 MB, hanya di memori.
const faceUpload = multer({
  storage: multer.memoryStorage(),
  limits: { fileSize: 2 * 1024 * 1024 },
  fileFilter: (req, file, callback) => callback(null, ['image/jpeg', 'image/png'].includes(file.mimetype)),
});

router.post('/lecturer/classes/:classId/attendance-sessions', ...lecturerGuard, controller.openSession);
router.get('/lecturer/classes/:classId/attendance-sessions', ...lecturerGuard, controller.listSessions);
router.get('/lecturer/classes/:classId/attendance-recap', ...lecturerGuard, controller.getRecap);
router.get('/lecturer/attendance-sessions/:sessionId', ...lecturerGuard, controller.getSession);
router.post('/lecturer/attendance-sessions/:sessionId/close', ...lecturerGuard, controller.closeSession);
router.delete('/lecturer/attendance-sessions/:sessionId', ...lecturerGuard, controller.deleteSession);
router.put('/lecturer/attendance-sessions/:sessionId/students/:studentId', ...lecturerGuard, controller.setStatus);

router.get('/student/classes/:classId/attendance', ...studentGuard, controller.getStudentAttendance);
router.post(
  '/student/attendance-sessions/:sessionId/check-in',
  ...studentGuard,
  faceUpload.fields([{ name: 'selfie', maxCount: 1 }, { name: 'selfieTurn', maxCount: 1 }]),
  controller.checkIn,
);

module.exports = router;
