const accountService = require('../services/accountService');
const historyService = require('../services/historyService');
const store = require('../services/accountStore');
const { setSessionCookie, clearSessionCookie } = require('../middleware/session');
const logger = require('../utils/logger');

const STATUS_CODES = { 'Bad Request': 400, Unauthorized: 401, 'Not Found': 404, Conflict: 409, 'Too Many Requests': 429 };

// Express 4 doesn't catch errors of async handlers itself
const handle = action => async (req, res) => {
  try {
    await action(req, res);
  } catch (error) {
    logger.error('Error in an account request', { error: error.message });
    res.status(500).json({ error: 'Internal Server Error', message: 'Something went wrong. Please try again.' });
  }
};

const startSession = (action, successCode) => handle(async (req, res) => {
  const result = await action(req.body);
  if (!result.success) {
    return res.status(STATUS_CODES[result.error] || 500).json({
      error: result.error, message: result.message, field: result.field
    });
  }
  // Leave no session behind when someone else was logged in
  await accountService.logOut(req.sessionToken);
  setSessionCookie(req, res, result.token);
  return res.status(successCode).json({ success: true });
});

/** Create an account and log in */
const signUp = startSession(accountService.signUp, 201);

const logIn = startSession(accountService.logIn, 200);

const logOut = handle(async (req, res) => {
  await accountService.logOut(req.sessionToken);
  clearSessionCookie(req, res);
  return res.json({ success: true });
});

/** Who is logged in, which questions they solved and which exams they finished. The user is null without a log-in. */
const getAccount = handle(async (req, res) => {
  if (!req.user) return res.json({ user: null });
  await accountService.extendSession(req.sessionToken, req.user);
  setSessionCookie(req, res, req.sessionToken);
  const [solved, exams] = await Promise.all([store.getSolved(req.user.id), store.getExams(req.user.id)]);
  return res.json({
    user: { username: req.user.username },
    solved: Object.keys(solved),
    exams: exams.map(({ name, category, at, percent }) => ({ name, category, at, percent }))
  });
});

const getProfile = handle(async (req, res) => {
  if (!req.user) return res.status(401).json({ error: 'Unauthorized', message: 'Log in to see your profile.' });
  return res.json(await historyService.getProfile(req.user, String(req.query.timeZone || 'UTC')));
});

/** Every answer check of the user, the oldest first. Solved questions and exams are in getAccount. */
const getHistory = handle(async (req, res) => {
  if (!req.user) return res.status(401).json({ error: 'Unauthorized', message: 'Log in to see your history.' });
  return res.json({ checks: await store.getChecks(req.user.id) });
});

/** Add what the user did in this browser before they logged in */
const importHistory = handle(async (req, res) => {
  if (!req.user) return res.status(401).json({ error: 'Unauthorized', message: 'Log in to add your history.' });
  await historyService.importHistory(req.user.id, req.body);
  return res.json({ success: true });
});

module.exports = {
  signUp,
  logIn,
  logOut,
  getAccount,
  getProfile,
  getHistory,
  importHistory
};
