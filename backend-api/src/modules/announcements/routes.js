const express = require('express');
const { authenticate, requireRole, requirePasswordChanged } = require('../../middlewares/authenticate');
const controller = require('./controller');
const { loadAdminScope } = require('../admin/scope');

const router = express.Router();
// Cakupan admin dimuat hanya untuk admin; peran lain lanjut tanpa adminScope.
const adminScopeIfAdmin = (req, res, next) => (req.user.role === 'admin' ? loadAdminScope(req, res, next) : next());
const anyRole = [authenticate, requirePasswordChanged, adminScopeIfAdmin];
const writers = [authenticate, requireRole('admin', 'lecturer'), requirePasswordChanged, adminScopeIfAdmin];
const classReaders = [authenticate, requireRole('student', 'lecturer'), requirePasswordChanged];

router.get('/announcements', ...anyRole, controller.list);
router.get('/announcements/mine', ...writers, controller.mine);
router.post('/announcements', ...writers, controller.create);
router.put('/announcements/:id', ...writers, controller.update);
router.delete('/announcements/:id', ...writers, controller.remove);
router.get('/classes/:classId/announcements', ...classReaders, controller.forClass);

module.exports = router;
