const express = require('express');
const { authenticate, requireRole, requirePasswordChanged } = require('../../middlewares/authenticate');
const controller = require('./controller');

const router = express.Router();
const lecturerGuard = [authenticate, requireRole('lecturer'), requirePasswordChanged];

router.post('/lecturer/classes/:classId/attendance-sessions', ...lecturerGuard, controller.openSession);
router.get('/lecturer/classes/:classId/attendance-sessions', ...lecturerGuard, controller.listSessions);
router.get('/lecturer/classes/:classId/attendance-recap', ...lecturerGuard, controller.getRecap);
router.get('/lecturer/attendance-sessions/:sessionId', ...lecturerGuard, controller.getSession);
router.post('/lecturer/attendance-sessions/:sessionId/close', ...lecturerGuard, controller.closeSession);
router.delete('/lecturer/attendance-sessions/:sessionId', ...lecturerGuard, controller.deleteSession);
router.put('/lecturer/attendance-sessions/:sessionId/students/:studentId', ...lecturerGuard, controller.setStatus);

module.exports = router;
