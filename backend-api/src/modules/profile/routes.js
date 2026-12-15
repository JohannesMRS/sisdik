const express = require('express');
const { authenticate, requirePasswordChanged } = require('../../middlewares/authenticate');
const { validate, handle } = require('../attendance/controller');
const { validateId } = require('../admin/schema');
const { selfProfileSchema } = require('./schema');
const service = require('./service');

const router = express.Router();
const guard = [authenticate, requirePasswordChanged];

router.patch('/me/profile', ...guard, handle((req) => service.updateMyProfile(req.user, validate(selfProfileSchema, req.body), req.ip)));
router.get('/users/:id/profile', ...guard, handle((req) => service.getUserProfile(req.user, validateId(req.params.id))));

module.exports = router;
