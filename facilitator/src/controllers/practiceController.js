const questionService = require('../services/questionService');
const examService = require('../services/examService');
const vmService = require('../services/vmService');
const logger = require('../utils/logger');

const STATUS_CODES = { Locked: 403, 'Not Found': 404, Unavailable: 503, Conflict: 409, 'Exam already exists': 409 };

function send(res, result, successCode = 200) {
  if (result.success) {
    return res.status(successCode).json(result.data);
  }
  return res.status(STATUS_CODES[result.error] || 500).json({
    error: result.error,
    message: result.message,
    currentExamId: result.currentExamId
  });
}

const questionNotFound = { success: false, error: 'Not Found', message: 'Question not found' };

/**
 * Find the question of a request. "environment" is what the user chose, "vm" or "containers".
 * @returns {Object} { entry }, or { problem } when it is missing or locked
 */
function findOpenQuestion(questionId, environment) {
  const entry = questionService.findQuestion(questionId);
  if (!entry) return { problem: questionNotFound };
  return vmService.isLocked(entry.summary, environment) ? { problem: vmService.LOCKED } : { entry };
}

/** List all questions that can be practiced on their own. Locked ones come without their text. */
function listQuestions(req, res) {
  try {
    return res.json(questionService.listQuestions().map(summary => (
      vmService.isLocked(summary, req.query.environment) ? { ...summary, question: undefined, isLocked: true } : summary
    )));
  } catch (error) {
    logger.error('Error listing questions', { error: error.message });
    return send(res, { success: false, error: 'Failed to list questions', message: error.message });
  }
}

/** Get the solution of a question as Markdown */
function getSolution(req, res) {
  const { entry, problem } = findOpenQuestion(req.params.questionId, req.query.environment);
  return send(res, problem || { success: true, data: { solution: entry.solution } });
}

/** Tell if virtual machines can be chosen on this computer */
async function getVirtualMachines(req, res) {
  return res.json(await vmService.getStatus());
}

/** Start a practice session with one question */
async function startPractice(req, res) {
  const { entry, problem } = findOpenQuestion(req.body.questionId, req.body.environment);
  if (problem) return send(res, problem);
  return send(res, await examService.createPractice(entry, req.body.userAgent), 201);
}

/** Move an open practice session to another question, or reset the current one */
async function changeQuestion(req, res) {
  const { entry, problem } = findOpenQuestion(req.body.questionId, req.body.environment);
  if (problem) return send(res, problem);
  return send(res, await examService.changePracticeQuestion(req.params.examId, entry), 202);
}

module.exports = {
  listQuestions,
  getSolution,
  getVirtualMachines,
  startPractice,
  changeQuestion
};
