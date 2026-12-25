const questionService = require('../services/questionService');
const examService = require('../services/examService');
const logger = require('../utils/logger');

const STATUS_CODES = { 'Not Found': 404, Conflict: 409, 'Exam already exists': 409 };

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

/** List all questions that can be practiced on their own */
function listQuestions(req, res) {
  try {
    return res.json(questionService.listQuestions());
  } catch (error) {
    logger.error('Error listing questions', { error: error.message });
    return send(res, { success: false, error: 'Failed to list questions', message: error.message });
  }
}

/** Get the solution of a question as Markdown */
function getSolution(req, res) {
  const entry = questionService.findQuestion(req.params.questionId);
  return send(res, entry ? { success: true, data: { solution: entry.solution } } : questionNotFound);
}

/** Start a practice session with one question */
async function startPractice(req, res) {
  const entry = questionService.findQuestion(req.body.questionId);
  if (!entry) return send(res, questionNotFound);
  return send(res, await examService.createPractice(entry, req.body.userAgent), 201);
}

/** Move an open practice session to another question, or reset the current one */
async function changeQuestion(req, res) {
  const entry = questionService.findQuestion(req.body.questionId);
  if (!entry) return send(res, questionNotFound);
  return send(res, await examService.changePracticeQuestion(req.params.examId, entry), 202);
}

module.exports = {
  listQuestions,
  getSolution,
  startPractice,
  changeQuestion
};
