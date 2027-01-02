/**
 * Daily Service
 * One practice question a day, the same for everybody. A day is a UTC day.
 */

const crypto = require('crypto');
const redisClient = require('../utils/redisClient');
const questionService = require('./questionService');
const store = require('./accountStore');

const FIRST_DAY = '2026-12-01';
const KEY = 'daily:questions'; // Hash: date -> question ID
const DAY_MS = 24 * 60 * 60 * 1000;

const toDate = time => new Date(time).toISOString().slice(0, 10);
const hash = text => crypto.createHash('sha256').update(text).digest('hex');

/** All dates from the first day to today, oldest first */
function listDates(today) {
  // A server clock that is behind still gets a challenge for its own day
  const dates = [];
  for (let time = Math.min(Date.parse(FIRST_DAY), Date.parse(today)); time <= Date.parse(today); time += DAY_MS) {
    dates.push(toDate(time));
  }
  return dates;
}

/**
 * Pick the question of a day. The questions take turns in a fixed, mixed order,
 * so none comes back before all others had their turn.
 * @param {string} date - "YYYY-MM-DD"
 * @param {Array<string>} ids - Question IDs in any order
 * @returns {string}
 */
function pickQuestionId(date, ids) {
  const order = ids.map(id => [hash(id), id]).sort(([a], [b]) => (a < b ? -1 : 1));
  const day = Math.round((Date.parse(date) - Date.parse(FIRST_DAY)) / DAY_MS);
  return order[((day % order.length) + order.length) % order.length][1];
}

/** New questions move the turns of the others, so a pick can be one of the last days. Then take one that isn't. */
function pickUnused(date, ids, recentIds) {
  const picked = pickQuestionId(date, ids);
  return recentIds.includes(picked) ? pickQuestionId(date, ids.filter(id => !recentIds.includes(id))) : picked;
}

/**
 * Get the question ID of every day, and save those that have none yet
 * @returns {Promise<Object>} { [date]: question ID }
 */
async function getQuestionIds(dates, ids) {
  const client = await redisClient.getClient();
  const saved = await client.hGetAll(KEY);
  const today = dates[dates.length - 1];
  const isGone = date => date === today && !ids.includes(saved[date]);
  const open = dates.filter(date => !saved[date] || isGone(date));
  if (open.length === 0) return saved;

  const transaction = client.multi();
  open.forEach(date => {
    const index = dates.indexOf(date);
    const recentIds = dates.slice(Math.max(0, index - ids.length + 1), index).map(day => saved[day]);
    // Only a question that no longer exists is replaced. Otherwise the first request decides.
    const save = saved[date] ? 'hSet' : 'hSetNX';
    saved[date] = pickUnused(date, ids, recentIds);
    transaction[save](KEY, date, saved[date]);
  });
  await transaction.exec();
  return client.hGetAll(KEY);
}

/**
 * Find the days whose question got full points on the day itself
 * @param {Array<Object>} checks - Saved answer checks: { at, id, score, possible }
 * @param {Array<Object>} days - { date, id }, oldest first
 * @returns {Array<string>} Dates, oldest first
 */
function getCompleted(checks, days) {
  const solved = new Set(checks
    .filter(({ score, possible }) => possible > 0 && score === possible)
    .map(({ at, id }) => `${toDate(at)} ${id}`));
  return days.filter(({ date, id }) => solved.has(`${date} ${id}`)).map(({ date }) => date);
}

/**
 * Get today's challenge and all earlier ones
 * @param {Object|null} user - The logged-in user
 * @param {Date} [now]
 */
async function getDaily(user, now = new Date()) {
  const today = toDate(now);
  const dates = listDates(today);
  // The challenge is the same for everybody, so it must work on every computer
  const questions = new Map(questionService.listQuestions().filter(({ needs }) => needs !== 'vm').map(question => [question.id, question]));
  if (questions.size === 0) throw new Error('There are no practice questions');

  const [questionIds, checks] = await Promise.all([
    getQuestionIds(dates, [...questions.keys()]),
    user ? store.getChecks(user.id) : null
  ]);
  const days = dates.map(date => ({ date, id: questionIds[date] }));

  return {
    today,
    nextAt: new Date(Date.parse(today) + DAY_MS).toISOString(),
    question: questions.get(questionIds[today]),
    days: days.filter(({ id }) => questions.has(id)).map(({ date, id }) => {
      const { title, category, difficulty } = questions.get(id);
      return { date, id, title, category, difficulty };
    }),
    // Also counts days whose question was removed later, so that nobody loses a streak
    completed: checks && getCompleted(checks, days)
  };
}

module.exports = {
  pickQuestionId,
  getCompleted,
  getDaily
};
