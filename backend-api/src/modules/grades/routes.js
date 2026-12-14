const express = require('express');
const { authenticate, requireRole, requirePasswordChanged } = require('../../middlewares/authenticate');
const controller = require('./controller');

const router = express.Router();
const studentGuard = [authenticate, requireRole('student'), requirePasswordChanged];

router.get('/student/transcript', ...studentGuard, controller.getTranscript);

module.exports = router;
