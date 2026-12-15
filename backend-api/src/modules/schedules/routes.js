const express = require('express');
const { authenticate, requireRole, requirePasswordChanged } = require('../../middlewares/authenticate');
const controller = require('./controller');
const { loadAdminScope } = require('../admin/scope');

const router = express.Router();
const lecturerGuard = [authenticate, requireRole('lecturer'), requirePasswordChanged];
const adminGuard = [authenticate, requireRole('admin'), requirePasswordChanged, loadAdminScope];

router.get('/admin/classes/:id/schedules', ...adminGuard, controller.listSchedules);
router.post('/admin/classes/:id/schedules', ...adminGuard, controller.createSchedule);
router.put('/admin/classes/:id/schedules/:scheduleId', ...adminGuard, controller.updateSchedule);
router.delete('/admin/classes/:id/schedules/:scheduleId', ...adminGuard, controller.deleteSchedule);
router.get('/lecturer/schedule', ...lecturerGuard, controller.weeklySchedule);

module.exports = router;
