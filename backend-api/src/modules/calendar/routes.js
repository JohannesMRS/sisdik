const express = require('express');
const { authenticate, requireRole, requirePasswordChanged } = require('../../middlewares/authenticate');
const controller = require('./controller');
const { loadAdminScope, requireDepartmentAdmin } = require('../admin/scope');

const router = express.Router();
const deptGuard = [authenticate, requireRole('admin'), requirePasswordChanged, loadAdminScope, requireDepartmentAdmin];

router.get('/academic-events', authenticate, requirePasswordChanged, controller.list);
router.post('/admin/academic-events', ...deptGuard, controller.create);
router.put('/admin/academic-events/:id', ...deptGuard, controller.update);
router.delete('/admin/academic-events/:id', ...deptGuard, controller.remove);

module.exports = router;
