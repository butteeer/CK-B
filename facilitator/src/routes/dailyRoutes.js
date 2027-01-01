const express = require('express');
const dailyController = require('../controllers/dailyController');
const { requireDatabase } = require('../middleware/database');
const { loadUser } = require('../middleware/session');

const router = express.Router();

/**
 * @route GET /api/v1/daily
 * @desc Get today's challenge, all earlier ones, and the days the logged-in user completed
 * @access Public
 */
router.get('/', requireDatabase, loadUser, dailyController.getDaily);

module.exports = router;
