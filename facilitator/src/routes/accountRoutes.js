const express = require('express');
const accountController = require('../controllers/accountController');
const { requireDatabase } = require('../middleware/database');
const { loadUser } = require('../middleware/session');

const router = express.Router();

// Browsers let other websites send forms here, but not JSON
router.post('*', (req, res, next) => {
  if (req.is('application/json')) return next();
  return res.status(415).json({ error: 'Unsupported Media Type', message: 'Send the request as JSON.' });
});

router.use(requireDatabase, loadUser);

/**
 * @route GET /api/v1/account
 * @desc Get the logged-in user, or null
 * @access Public
 */
router.get('/', accountController.getAccount);

/**
 * @route GET /api/v1/account/profile?timeZone=Europe/Berlin
 * @desc Get the activity, progress and exam scores of the logged-in user
 * @access Private
 */
router.get('/profile', accountController.getProfile);

/**
 * @route GET /api/v1/account/history
 * @desc Get every answer check of the logged-in user
 * @access Private
 */
router.get('/history', accountController.getHistory);

/**
 * @route POST /api/v1/account/signup
 * @desc Create an account and log in
 * @access Public
 */
router.post('/signup', accountController.signUp);

/**
 * @route POST /api/v1/account/login
 * @access Public
 */
router.post('/login', accountController.logIn);

/**
 * @route POST /api/v1/account/logout
 * @access Public
 */
router.post('/logout', accountController.logOut);

/**
 * @route POST /api/v1/account/import
 * @desc Add history that was saved in the browser, without an account
 * @access Private
 */
router.post('/import', accountController.importHistory);

module.exports = router;
