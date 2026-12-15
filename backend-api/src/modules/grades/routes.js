const express = require('express');
const { authenticate, requireRole, requirePasswordChanged } = require('../../middlewares/authenticate');
const controller = require('./controller');

const router = express.Router();
const studentGuard = [authenticate, requireRole('student'), requirePasswordChanged];
const lecturerGuard = [authenticate, requireRole('lecturer'), requirePasswordChanged];

router.get('/student/transcript', ...studentGuard, controller.getTranscript);

// Nilai akhir kelas (dosen pengampu). `submit` sebelum `:studentId` agar tidak tertangkap sebagai ID.
router.get('/lecturer/classes/:classId/final-grades', ...lecturerGuard, controller.getFinalGrades);
router.post('/lecturer/classes/:classId/final-grades/submit', ...lecturerGuard, controller.submitFinalGrades);
router.put('/lecturer/classes/:classId/final-grades/:studentId', ...lecturerGuard, controller.saveFinalGrade);
router.post('/lecturer/classes/:classId/final-grades/:studentId/revisions', ...lecturerGuard, controller.requestRevision);

module.exports = router;
