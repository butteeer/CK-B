const express = require('express');
const practiceController = require('../controllers/practiceController');
const { requireDatabase } = require('../middleware/database');

const router = express.Router();

/**
 * @route GET /api/v1/practice/questions
 * @desc List all questions that can be practiced on their own
 * @access Public
 */
router.get('/questions', practiceController.listQuestions);

/**
 * @route GET /api/v1/practice/questions/:questionId/solution
 * @desc Get the solution of a question
 * @access Public
 */
router.get('/questions/:questionId/solution', practiceController.getSolution);

/**
 * @route POST /api/v1/practice
 * @desc Start a practice session. Its status, checks and end use the exam routes
 * @access Public
 */
router.post('/', requireDatabase, practiceController.startPractice);

/**
 * @route POST /api/v1/practice/:examId/question
 * @desc Prepare another question, or the same one again, on the running cluster
 * @access Public
 */
router.post('/:examId/question', requireDatabase, practiceController.changeQuestion);

module.exports = router;
