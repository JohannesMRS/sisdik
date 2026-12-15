const express = require('express');
const { authenticate, requirePasswordChanged } = require('../../middlewares/authenticate');
const { handle } = require('../attendance/controller');
const { getHome } = require('./service');

const router = express.Router();
router.get('/home', authenticate, requirePasswordChanged, handle((req) => getHome(req.user)));

module.exports = router;
