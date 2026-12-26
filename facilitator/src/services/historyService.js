/**
 * History Service
 * Records what users do, and turns it into the numbers on the profile page
 */

const store = require('./accountStore');
const questionService = require('./questionService');
const logger = require('../utils/logger');

const CALENDAR_DAYS = 53 * 7;
const RECENT_ITEMS = 15;
const DAY_MS = 24 * 60 * 60 * 1000;

const isFullScore = ({ score, possibleScore }) => possibleScore > 0 && score === possibleScore;

// Practice sessions carry the question's own ID. In an exam it is built from the exam's ID.
function toQuestionId(examInfo, questionId) {
  return examInfo.practice ? examInfo.practice.id : `${examInfo.id}-${questionId}`;
}

/**
 * Record an answer check. Never throws: a check must not fail because of its history.
 * @param {string} userId
 * @param {Object} examInfo - The session the question belongs to
 * @param {Object} result - Data from examService.evaluateQuestion
 */
async function recordCheck(userId, examInfo, { questionId, score, possibleScore }) {
  try {
    const at = new Date().toISOString();
    const id = toQuestionId(examInfo, questionId);
    await store.addCheck(userId, { at, id, score, possible: possibleScore });
    if (isFullScore({ score, possibleScore })) await store.addSolved(userId, [id], at);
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
    await store.saveExam(userId, {
      id: result.examId,
      at: result.completedAt,
      name: examInfo.name,
      category: examInfo.category,
      score: result.totalScore,
      possible: result.totalPossibleScore,
      percent: result.percentageScore
    });
    const solved = result.evaluationResults
      .filter(({ verificationResults }) => verificationResults.length > 0 && verificationResults.every(step => step.validAnswer))
      .map(question => toQuestionId(examInfo, question.id));
    await store.addSolved(userId, solved, result.completedAt);
  } catch (error) {
    logger.error('Error recording an exam', { error: error.message });
  }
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
  recordCheck,
  recordExam,
  getStreaks,
  getProfile
};
