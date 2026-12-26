/**
 * Account Service
 * Sign-up, log-in and sessions
 */

const crypto = require('crypto');
const { promisify } = require('util');
const store = require('./accountStore');
const questionService = require('./questionService');
const logger = require('../utils/logger');

const scrypt = promisify(crypto.scrypt);

const SESSION_SECONDS = 30 * 24 * 60 * 60;
const LOGIN_PERIOD_SECONDS = 15 * 60;
const MAX_LOGIN_ATTEMPTS = 10;

const USERNAME_PATTERN = /^[a-z0-9][a-z0-9_-]{2,19}$/i;
const PASSWORD_MIN = 8;
const PASSWORD_MAX = 128;

const HASH_OPTIONS = { N: 2 ** 15, r: 8, p: 3, maxmem: 64 * 1024 * 1024 };
const HASH_BYTES = 32;

const fail = (error, message, field) => ({ success: false, error, message, field });
const hashToken = token => crypto.createHash('sha256').update(token).digest('hex');

async function hashPassword(password) {
  const salt = crypto.randomBytes(16);
  const hash = await scrypt(password.normalize('NFKC'), salt, HASH_BYTES, HASH_OPTIONS);
  // The settings are stored too, so they can be raised later without breaking old passwords
  const { N, r, p } = HASH_OPTIONS;
  return ['scrypt', N, r, p, salt.toString('base64'), hash.toString('base64')].join('$');
}

async function verifyPassword(password, stored) {
  const [, N, r, p, salt, hash] = stored.split('$');
  const expected = Buffer.from(hash, 'base64');
  const actual = await scrypt(password.normalize('NFKC'), Buffer.from(salt, 'base64'), expected.length, {
    N: Number(N), r: Number(r), p: Number(p), maxmem: HASH_OPTIONS.maxmem
  });
  return crypto.timingSafeEqual(actual, expected);
}

// Compared against when a username doesn't exist, so both cases take equally long
const unknownUserHash = hashPassword(crypto.randomBytes(16).toString('hex'));

function checkPassword(password) {
  if (typeof password !== 'string' || password.length < PASSWORD_MIN) {
    return fail('Bad Request', `Use at least ${PASSWORD_MIN} characters.`, 'password');
  }
  if (password.length > PASSWORD_MAX) {
    return fail('Bad Request', `Use at most ${PASSWORD_MAX} characters.`, 'password');
  }
  return null;
}

async function startSession(user) {
  const token = crypto.randomBytes(32).toString('base64url');
  // Only the hash is stored, so a copy of the database can't be used to log in
  await store.createSession(hashToken(token), user.id, SESSION_SECONDS);
  return token;
}

/**
 * Create an account and log in
 * @param {Object} data - { username, password, solved: question IDs to take over }
 * @returns {Promise<Object>} Result object, with the session token on success
 */
async function signUp({ username, password, solved }) {
  if (typeof username !== 'string' || !USERNAME_PATTERN.test(username)) {
    return fail('Bad Request', 'Use 3 to 20 letters, numbers, - or _, and start with a letter or number.', 'username');
  }
  const passwordProblem = checkPassword(password);
  if (passwordProblem) return passwordProblem;

  const user = {
    id: crypto.randomUUID(),
    username,
    passwordHash: await hashPassword(password),
    createdAt: new Date().toISOString()
  };
  if (!await store.createUser(user)) {
    return fail('Conflict', 'This username is taken. Try another one.', 'username');
  }

  if (Array.isArray(solved) && solved.length > 0) {
    const known = questionService.listQuestions().map(question => question.id);
    // Nobody knows when these were solved, so they get no date and no place on the calendar
    await store.addSolved(user.id, known.filter(id => solved.includes(id)), '');
  }

  logger.info(`Account ${user.id} created`);
  return { success: true, token: await startSession(user) };
}

async function logIn({ username, password }) {
  const wrong = fail('Unauthorized', 'The username or password is wrong.');
  if (typeof username !== 'string' || !USERNAME_PATTERN.test(username)
    || typeof password !== 'string' || password.length > PASSWORD_MAX) {
    return wrong;
  }

  if (await store.countLoginAttempt(username, LOGIN_PERIOD_SECONDS) > MAX_LOGIN_ATTEMPTS) {
    return fail('Too Many Requests', 'Too many failed attempts. Wait 15 minutes and try again.');
  }

  const user = await store.findUserByName(username);
  const isRight = await verifyPassword(password, user ? user.passwordHash : await unknownUserHash);
  if (!user || !isRight) return wrong;

  await store.clearLoginAttempts(username);
  return { success: true, token: await startSession(user) };
}

async function logOut(token) {
  if (token) await store.deleteSession(hashToken(token));
}

/** @returns {Promise<Object|null>} The user of a session token */
async function getSessionUser(token) {
  if (!token) return null;
  const userId = await store.getSessionUserId(hashToken(token));
  return userId ? store.getUser(userId) : null;
}

const extendSession = (token, user) => store.extendSession(hashToken(token), user.id, SESSION_SECONDS);

/** Set a new password and end every session of the user */
async function resetPassword(username, password) {
  const passwordProblem = checkPassword(password);
  if (passwordProblem) return passwordProblem;
  const user = await store.findUserByName(username);
  if (!user) return fail('Not Found', 'There is no account with this username.');
  await store.setPasswordHash(user.id, await hashPassword(password));
  await store.deleteAllSessions(user.id);
  await store.clearLoginAttempts(username);
  return { success: true };
}

async function deleteAccount(username) {
  const user = await store.findUserByName(username);
  if (!user) return fail('Not Found', 'There is no account with this username.');
  await store.deleteUser(user);
  return { success: true };
}

module.exports = {
  SESSION_SECONDS,
  signUp,
  logIn,
  logOut,
  getSessionUser,
  extendSession,
  resetPassword,
  deleteAccount
};
