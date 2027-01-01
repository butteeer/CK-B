const accountService = require('../services/accountService');
const { sendUnavailable } = require('./database');
const logger = require('../utils/logger');

const COOKIE = 'ckb_session';

function readToken(req) {
  const match = /(?:^|;\s*)ckb_session=([\w-]+)/.exec(req.headers.cookie || '');
  return match ? match[1] : null;
}

function cookieOptions(req) {
  return {
    httpOnly: true,
    sameSite: 'lax',
    secure: req.get('x-forwarded-proto') === 'https',
    path: '/'
  };
}

function setSessionCookie(req, res, token) {
  res.cookie(COOKIE, token, { ...cookieOptions(req), maxAge: accountService.SESSION_SECONDS * 1000 });
}

function clearSessionCookie(req, res) {
  res.clearCookie(COOKIE, cookieOptions(req));
}

/** Set req.user when someone is logged in, or null */
async function loadUser(req, res, next) {
  req.user = null;
  req.sessionToken = readToken(req);
  try {
    req.user = await accountService.getSessionUser(req.sessionToken);
  } catch (error) {
    // The connection was just lost. Going on would treat a logged-in user like a visitor.
    logger.error('Error reading the session', { error: error.message });
    return sendUnavailable(res);
  }
  return next();
}

module.exports = {
  loadUser,
  setSessionCookie,
  clearSessionCookie
};
