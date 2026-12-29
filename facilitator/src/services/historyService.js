/**
 * History Service
 * Records what users do, and turns it into the numbers on the profile page
 */

const store = require('./accountStore');
const questionService = require('./questionService');
const logger = require('../utils/logger');

const CALENDAR_DAYS = 53 * 7;
const RECENT_ITEMS = 15;
const MAX_IMPORT = 1000;
const MAX_SAVED = 10000;
const DAY_MS = 24 * 60 * 60 * 1000;

const isFullScore = ({ score, possibleScore }) => possibleScore > 0 && score === possibleScore;

// Practice sessions carry the question's own ID. In an exam it is built from the exam's ID.
function toQuestionId(examInfo, questionId) {
  return examInfo.practice ? examInfo.practice.id : `${examInfo.id}-${questionId}`;
}

// Questions that only exist in full exams don't count as solved, nobody could find them in the list
function onlyPractice(questionIds) {
  const known = new Set(questionService.listQuestions().map(question => question.id));
  return questionIds.filter(id => known.has(id));
}

/** An answer check, the way it is saved in the history, and the question if it is solved now */
function toCheck(examInfo, { questionId, score, possibleScore }) {
  const id = toQuestionId(examInfo, questionId);
  return {
    check: { at: new Date().toISOString(), id, score, possible: possibleScore },
    solved: isFullScore({ score, possibleScore }) ? onlyPractice([id]) : []
  };
}

/** A finished exam, the way it is saved in the history, and the questions solved in it */
function toExam(examInfo, result) {
  return {
    exam: {
      id: result.examId,
      at: result.completedAt,
      name: examInfo.name,
      category: examInfo.category,
      score: result.totalScore,
      possible: result.totalPossibleScore,
      percent: result.percentageScore
    },
    solved: onlyPractice(result.evaluationResults
      .filter(({ verificationResults }) => verificationResults.length > 0 && verificationResults.every(step => step.validAnswer))
      .map(question => toQuestionId(examInfo, question.id)))
  };
}

/**
 * Record an answer check. Never throws: a check must not fail because of its history.
 * @param {string} userId
 * @param {Object} examInfo - The session the question belongs to
 * @param {Object} result - Data from examService.evaluateQuestion
 */
async function recordCheck(userId, examInfo, result) {
  try {
    const { check, solved } = toCheck(examInfo, result);
    await store.addCheck(userId, check);
    await store.addSolved(userId, solved, check.at);
  } catch (error) {
    logger.error('Error recording an answer check', { error: error.message });
  }
}

/**
 * Record a finished exam. Never throws.
 * @param {string} userId
 * @param {Object} examInfo - The exam
 * @param {Object} result - Data from jumphostService.evaluateExamOnJumphost
 */
async function recordExam(userId, examInfo, result) {
  if (examInfo.practice) return;
  try {
    const { exam, solved } = toExam(examInfo, result);
    await store.saveExam(userId, exam);
    await store.addSolved(userId, solved, exam.at);
  } catch (error) {
    logger.error('Error recording an exam', { error: error.message });
  }
}

// --- Import ---

/** @returns {string|null} The date in the format of the history, null when it can't be right */
function readDate(value) {
  const time = typeof value === 'string' ? Date.parse(value) : NaN;
  return time > 0 && time <= Date.now() ? new Date(time).toISOString() : null;
}

const isScore = ({ score, possible }) => Number.isInteger(score) && Number.isInteger(possible)
  && score >= 0 && score <= possible && possible > 0 && possible <= 1000;

/**
 * Add what someone did without an account. It comes from their browser, so nothing
 * in it can be trusted: everything that doesn't look like history is left out.
 * @param {string} userId
 * @param {Object} data - { solved: { [questionId]: date or '' }, checks: [], exams: {} }
 */
async function importHistory(userId, data) {
  const known = new Set(questionService.listQuestionIds());
  const list = value => Object.values(value || {}).filter(item => item && typeof item === 'object').slice(-MAX_IMPORT);

  const checks = list(data.checks)
    .map(({ at, id, score, possible }) => ({ at: readDate(at), id, score, possible }))
    .filter(check => check.at && known.has(check.id) && isScore(check));
  const exams = list(data.exams)
    .map(({ id, at, name, category, score, possible }) => ({
      id, at: readDate(at), name, category, score, possible, percent: Math.round((score / possible) * 100)
    }))
    .filter(exam => exam.at && isScore(exam) && /^[\w-]{1,64}$/.test(exam.id)
      && [exam.id, exam.name, exam.category].every(text => typeof text === 'string' && text.length <= 200));

  await store.importChecks(userId, checks, MAX_SAVED);
  await store.importExams(userId, exams, MAX_SAVED);
  // Older versions didn't save when a question was solved. Those get no place on the calendar.
  const solvedByDate = new Map();
  Object.entries(data.solved || {}).filter(([id]) => known.has(id)).forEach(([id, at]) => {
    const date = readDate(at) || '';
    solvedByDate.set(date, [...(solvedByDate.get(date) || []), id]);
  });
  for (const [date, ids] of solvedByDate) await store.addSolved(userId, ids, date);
}

// --- Profile ---

/** Create a function that gives the local date of a moment, like "2026-12-26" */
function createDayFormatter(timeZone) {
  let format;
  try {
    format = new Intl.DateTimeFormat('en-CA', { timeZone, year: 'numeric', month: '2-digit', day: '2-digit' });
  } catch (error) {
    // Not a time zone the server knows
    format = new Intl.DateTimeFormat('en-CA', { timeZone: 'UTC', year: 'numeric', month: '2-digit', day: '2-digit' });
  }
  return date => format.format(new Date(date));
}

// Calendar dates are moved in UTC, where every day has 24 hours
const shiftDay = (day, offset) => new Date(Date.parse(day) + offset * DAY_MS).toISOString().slice(0, 10);

/** Longest run of days in a row, and the run that is still going on */
function getStreaks(activeDays, today) {
  let longest = 0;
  let length = 0;
  let previous = null;
  [...activeDays].sort().forEach(day => {
    length = previous && shiftDay(previous, 1) === day ? length + 1 : 1;
    longest = Math.max(longest, length);
    previous = day;
  });
  // Today isn't over yet, so a streak also counts when its last day is yesterday
  const isGoing = previous && previous >= shiftDay(today, -1);
  return { current: isGoing ? length : 0, longest };
}

function countBy(questions, solved, name) {
  const groups = new Map();
  questions.forEach(question => {
    const group = groups.get(question[name]) || { name: question[name], solved: 0, total: 0 };
    group.total += 1;
    if (question.id in solved) group.solved += 1;
    groups.set(group.name, group);
  });
  return [...groups.values()].sort((a, b) => b.total - a.total);
}

/**
 * Build the profile of a user
 * @param {Object} user
 * @param {string} timeZone - IANA time zone, decides where a day starts and ends
 * @param {Date} [now]
 */
async function getProfile(user, timeZone, now = new Date()) {
  const [solved, checks, exams] = await Promise.all([
    store.getSolved(user.id), store.getChecks(user.id), store.getExams(user.id)
  ]);
  const questions = questionService.listQuestions();
  const titles = new Map(questions.map(question => [question.id, question.title]));

  const dayOf = createDayFormatter(timeZone);
  const today = dayOf(now);
  const days = {};
  const addToDay = (at, name) => {
    const day = dayOf(at);
    days[day] = days[day] || { checks: 0, solved: 0, exams: 0 };
    days[day][name] += 1;
  };
  checks.forEach(check => addToDay(check.at, 'checks'));
  exams.forEach(exam => addToDay(exam.at, 'exams'));
  Object.values(solved).filter(Boolean).forEach(at => addToDay(at, 'solved'));

  const firstDay = shiftDay(today, 1 - CALENDAR_DAYS);
  const recent = [
    ...checks.slice(-RECENT_ITEMS).map(check => ({
      type: 'check',
      ...check,
      // Questions that only exist in full exams have no page to link to
      title: titles.get(check.id) || 'Exam question',
      practice: titles.has(check.id)
    })),
    ...exams.map(exam => ({ type: 'exam', ...exam }))
  ].sort((a, b) => b.at.localeCompare(a.at)).slice(0, RECENT_ITEMS);

  return {
    user: { username: user.username, createdAt: user.createdAt },
    today,
    days: Object.fromEntries(Object.entries(days).filter(([day]) => day >= firstDay)),
    activeDays: Object.keys(days).length,
    streak: getStreaks(Object.keys(days), today),
    totals: {
      solved: questions.filter(question => question.id in solved).length,
      questions: questions.length,
      checks: checks.length,
      exams: exams.length
    },
    categories: countBy(questions, solved, 'category'),
    topics: countBy(questions, solved, 'topic'),
    exams,
    recent
  };
}

module.exports = {
  toCheck,
  toExam,
  importHistory,
  recordCheck,
  recordExam,
  getStreaks,
  getProfile
};
