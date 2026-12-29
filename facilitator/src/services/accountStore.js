/**
 * Account Store
 * Everything that is saved about users. This is the only file that knows how it
 * is stored, so another database can replace Redis later.
 *
 *   user:<id>           hash   username, passwordHash, createdAt
 *   username:<name>     string user ID, by lower-case username
 *   session:<hash>      string user ID, by hashed session token. Expires.
 *   user:<id>:sessions  set    hashed session tokens of the user
 *   user:<id>:solved    hash   question ID -> when it was first solved, empty if unknown
 *   user:<id>:checks    list   answer checks as JSON
 *   user:<id>:exams     hash   exam ID -> finished exam as JSON
 *   login-failures:<name>      number of recent failed log-ins. Expires.
 */

const redisClient = require('../utils/redisClient');

const userKey = (id, part) => `user:${id}${part ? `:${part}` : ''}`;
const nameKey = username => `username:${username.toLowerCase()}`;
const sessionKey = tokenHash => `session:${tokenHash}`;
const failuresKey = username => `login-failures:${username.toLowerCase()}`;

/** @returns {Promise<boolean>} false when the username is taken */
async function createUser({ id, username, passwordHash, createdAt }) {
  const client = await redisClient.getClient();
  // The user is written first, so a reserved name always has a user behind it
  await client.hSet(userKey(id), { username, passwordHash, createdAt });
  if (await client.setNX(nameKey(username), id)) return true;
  await client.del(userKey(id));
  return false;
}

async function getUser(id) {
  const client = await redisClient.getClient();
  const user = await client.hGetAll(userKey(id));
  return user.username ? { id, ...user } : null;
}

async function findUserByName(username) {
  const client = await redisClient.getClient();
  const id = await client.get(nameKey(username));
  return id ? getUser(id) : null;
}

async function setPasswordHash(id, passwordHash) {
  const client = await redisClient.getClient();
  await client.hSet(userKey(id), { passwordHash });
}

async function deleteUser({ id, username }) {
  const client = await redisClient.getClient();
  await deleteAllSessions(id);
  await client.del([nameKey(username), userKey(id), userKey(id, 'solved'), userKey(id, 'checks'), userKey(id, 'exams')]);
}

// --- Sessions ---

async function createSession(tokenHash, userId, ttl) {
  const client = await redisClient.getClient();
  await client.multi()
    .setEx(sessionKey(tokenHash), ttl, userId)
    .sAdd(userKey(userId, 'sessions'), tokenHash)
    .expire(userKey(userId, 'sessions'), ttl)
    .exec();
}

async function getSessionUserId(tokenHash) {
  const client = await redisClient.getClient();
  return client.get(sessionKey(tokenHash));
}

async function extendSession(tokenHash, userId, ttl) {
  const client = await redisClient.getClient();
  await client.multi()
    .expire(sessionKey(tokenHash), ttl)
    .expire(userKey(userId, 'sessions'), ttl)
    .exec();
}

async function deleteSession(tokenHash) {
  const client = await redisClient.getClient();
  const userId = await client.getDel(sessionKey(tokenHash));
  if (userId) await client.sRem(userKey(userId, 'sessions'), tokenHash);
}

async function deleteAllSessions(userId) {
  const client = await redisClient.getClient();
  const tokenHashes = await client.sMembers(userKey(userId, 'sessions'));
  await client.del([userKey(userId, 'sessions'), ...tokenHashes.map(sessionKey)]);
}

// --- Failed log-ins ---

/** Count a log-in attempt. @returns {Promise<number>} attempts in the current period */
async function countLoginAttempt(username, period) {
  const client = await redisClient.getClient();
  const key = failuresKey(username);
  // Created with its expiry in one step, so a name can never stay locked forever
  const [, attempts] = await client.multi().set(key, 0, { EX: period, NX: true }).incr(key).exec();
  return attempts;
}

async function clearLoginAttempts(username) {
  const client = await redisClient.getClient();
  await client.del(failuresKey(username));
}

// --- History ---

/** Mark questions as solved. Keeps the date of questions that were solved before. */
async function addSolved(userId, questionIds, at) {
  if (questionIds.length === 0) return;
  const client = await redisClient.getClient();
  const transaction = client.multi();
  questionIds.forEach(id => transaction.hSetNX(userKey(userId, 'solved'), id, at));
  await transaction.exec();
}

/** @returns {Promise<Object>} { [questionId]: ISO date, or '' if unknown } */
async function getSolved(userId) {
  const client = await redisClient.getClient();
  return { ...await client.hGetAll(userKey(userId, 'solved')) };
}

async function addCheck(userId, check) {
  const client = await redisClient.getClient();
  await client.rPush(userKey(userId, 'checks'), JSON.stringify(check));
}

/** Add checks that were made without an account. Skips those that are already saved. */
async function importChecks(userId, checks, maxSaved) {
  const keyOf = ({ at, id }) => `${at} ${id}`;
  const saved = await getChecks(userId);
  const seen = new Set(saved.map(keyOf));
  const added = checks
    .filter(check => !seen.has(keyOf(check)) && seen.add(keyOf(check)))
    .slice(0, Math.max(0, maxSaved - saved.length));
  if (added.length === 0) return;
  const client = await redisClient.getClient();
  await client.rPush(userKey(userId, 'checks'), added.map(check => JSON.stringify(check)));
}

/** @returns {Promise<Array<Object>>} Oldest first */
async function getChecks(userId) {
  const client = await redisClient.getClient();
  return (await client.lRange(userKey(userId, 'checks'), 0, -1))
    .map(item => JSON.parse(item))
    // Imported checks are saved after newer ones
    .sort((a, b) => a.at.localeCompare(b.at));
}

/** Save a finished exam. Evaluating it again updates its score and keeps its date. */
async function saveExam(userId, exam) {
  const client = await redisClient.getClient();
  const earlier = await client.hGet(userKey(userId, 'exams'), exam.id);
  const at = earlier ? JSON.parse(earlier).at : exam.at;
  await client.hSet(userKey(userId, 'exams'), exam.id, JSON.stringify({ ...exam, at }));
}

/** Add exams that were finished without an account. Keeps those that are already saved. */
async function importExams(userId, exams, maxSaved) {
  const client = await redisClient.getClient();
  const free = maxSaved - await client.hLen(userKey(userId, 'exams'));
  const transaction = client.multi();
  exams.slice(0, Math.max(0, free)).forEach(exam => {
    transaction.hSetNX(userKey(userId, 'exams'), exam.id, JSON.stringify(exam));
  });
  await transaction.exec();
}

async function getExams(userId) {
  const client = await redisClient.getClient();
  return (await client.hVals(userKey(userId, 'exams')))
    .map(item => JSON.parse(item))
    .sort((a, b) => a.at.localeCompare(b.at));
}

module.exports = {
  createUser,
  getUser,
  findUserByName,
  setPasswordHash,
  deleteUser,
  createSession,
  getSessionUserId,
  extendSession,
  deleteSession,
  deleteAllSessions,
  countLoginAttempt,
  clearLoginAttempts,
  addSolved,
  getSolved,
  addCheck,
  importChecks,
  getChecks,
  saveExam,
  importExams,
  getExams
};
