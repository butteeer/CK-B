/**
 * Exam Service
 * Handles all business logic for exam operations
 */

const fs = require('fs');
const path = require('path');
const { v4: uuidv4 } = require('uuid');
const logger = require('../utils/logger');
const redisClient = require('../utils/redisClient');
const jumphostService = require('./jumphostService');
const MetricService = require('./metricService');
const historyService = require('./historyService');
const questionService = require('./questionService');
const vmService = require('./vmService');

// Question checks in progress, by exam ID. The promises never reject.
const runningQuestionChecks = new Map();

// Progress of the evaluations that are running, by exam ID: { done, total } in questions
const runningEvaluations = new Map();

// Practice sessions that are about to change their question, by exam ID
const startingChanges = new Set();

// Sessions that are being ended, by exam ID. Holds the promise of the result.
const runningEnds = new Map();

// Exam statuses in which the environment is up and not being evaluated
const CHECKABLE_STATUSES = ['READY', 'EVALUATION_FAILED'];

// Some questions need two worker nodes. Practice sessions always have them, so
// the cluster can be reused for every question.
const PRACTICE_WORKER_NODES = 2;

// About how long a practice question takes to start, in seconds. The other sessions use the time of their lab.
const WARM_UP = { sameCluster: 40, machines: 60, newMachines: 400 };

const alreadyExists = currentExamId => ({
  success: false,
  error: 'Exam already exists',
  message: 'Only one exam can be active at a time. End the current exam before creating a new one.',
  currentExamId
});

/**
 * Create a new exam. Everything about it comes from labs.json, only the options come from the request.
 * @param {Object} request - { id: lab ID, noTimeLimit, userAgent }, other fields are ignored
 * @returns {Promise<Object>} Result object with success status and data
 */
async function createExam({ id, noTimeLimit, userAgent }) {
  const exam = questionService.findExam(id);
  if (!exam) return { success: false, error: 'Not Found', message: 'Exam not found' };
  return createSession({ ...exam, noTimeLimit: noTimeLimit === true }, userAgent);
}

/**
 * Create a session, which is an exam or a practice question
 * @param {Object} examData - The lab, and the options of the session
 * @param {string} [userAgent] - Browser of the user
 * @returns {Promise<Object>} Result object with success status and data
 */
async function createSession(examData, userAgent) {
  try {
    // Check if there's already an active exam
    const currentExamId = await redisClient.getCurrentExamId();
    
    // If currentExamId exists, don't allow creating a new exam
    if (currentExamId) {
      logger.warn(`Attempted to create a new exam while exam ${currentExamId} is still active`);
      return alreadyExists(currentExamId);
    }
    
    const examId = uuidv4();
    
    // fetch exam config from the asset path and append it to the examData
    const examConfig = fs.readFileSync(path.join(process.cwd(),  examData.assetPath, 'config.json'), 'utf8');
    examData.config = JSON.parse(examConfig); 
    if (typeof userAgent === 'string') examData.userAgent = userAgent;

    //persist created at time
    examData.createdAt = new Date().toISOString();
    // Store exam information in Redis
    await redisClient.persistExamInfo(examId, examData);
    
    // Set initial exam status
    await redisClient.persistExamStatus(examId, 'CREATED');
    
    // Another request can have created an exam since the check above
    if (!await redisClient.claimCurrentExamId(examId)) {
      await redisClient.deleteAllExamData(examId);
      return alreadyExists(await redisClient.getCurrentExamId());
    }
    
    logger.info(`Exam created successfully with ID: ${examId}`);
    
    // Determine number of nodes required for the exam (default to 1 if not specified)
    const nodeCount = examData.practice ? PRACTICE_WORKER_NODES : examData.config.workerNodes || 1;
    
    // Set up the exam environment asynchronously
    // This will happen in the background while the response is sent back to the client
    setupExamEnvironmentAsync(examId, nodeCount, examData.practice?.questionId, examData.practice?.machines);
    
    // send metrics to metric server
    MetricService.sendMetrics(examId, {
      category: examData.category,
      labId: examData.config.lab,
      examName: examData.name,
      event: {
        userAgent: examData.userAgent
      }
    });

    return {
      success: true,
      data: {
        id: examId,
        status: 'CREATED',
        message: 'Exam created successfully and environment preparation started'
      }
    };
  } catch (error) {
    logger.error('Error creating exam', { error: error.message });
    return {
      success: false,
      error: 'Failed to create exam',
      message: error.message
    };
  }
}

/**
 * Set up the exam environment asynchronously
 * This function runs in the background and doesn't block the response
 * 
 * @param {string} examId - The exam ID
 * @param {number} nodeCount - Number of nodes to prepare
 * @param {string} [questionId] - Prepare only this question
 * @param {string} [machines] - State of the virtual machines, when the question needs them
 */
async function setupExamEnvironmentAsync(examId, nodeCount, questionId, machines) {
  try {
    // Call the jumphost service to set up the exam environment
    const result = await jumphostService.setupExamEnvironment(examId, nodeCount, questionId, machines);
    
    if (!result.success) {
      logger.error(`Failed to set up exam environment for exam ${examId}`, {
        error: result.error,
        details: result.details
      });
      // The jumphostService already updates the exam status on failure
      return;
    }
    
    logger.info(`Exam environment set up successfully for exam ${examId}`);
    // The jumphostService already updates the exam status on success
  } catch (error) {
    logger.error(`Unexpected error setting up exam environment for exam ${examId}`, {
      error: error.message
    });
    
    // Update exam status to PREPARATION_FAILED if not already done
    try {
      const currentStatus = await redisClient.getExamStatus(examId);
      if (currentStatus !== 'PREPARATION_FAILED') {
        await redisClient.persistExamStatus(examId, 'PREPARATION_FAILED');
      }
    } catch (statusError) {
      logger.error(`Failed to update exam status for exam ${examId}`, {
        error: statusError.message
      });
    }
  }
}

// The exam data of a practice session. "practice" is what tells it apart from an exam.
async function toPracticeData({ lab, questionId, machines, summary }) {
  const data = { ...lab, name: summary.title, practice: { id: summary.id, questionId, machines } };
  if (machines) {
    const { prepared } = await vmService.getStatus();
    data.warmUpTimeInSeconds = prepared[machines] ? WARM_UP.machines : WARM_UP.newMachines;
  }
  return data;
}

/**
 * Start a practice session with one question
 * @param {Object} entry - Question from questionService.findQuestion
 * @param {string} [userAgent] - Browser of the user
 * @returns {Promise<Object>} Result object with success status and data
 */
async function createPractice(entry, userAgent) {
  const problem = await vmService.findProblem(entry);
  return problem || createSession(await toPracticeData(entry), userAgent);
}

/**
 * Move a practice session to another question, or prepare the same one again
 *
 * Keeps the cluster, so this is much faster than starting a new session. Only a question
 * that needs the other kind of cluster gets a new one.
 *
 * @param {string} examId - The ID of the practice session
 * @param {Object} entry - Question from questionService.findQuestion
 * @returns {Promise<Object>} Result object with success status and data
 */
async function changePracticeQuestion(examId, entry) {
  const busy = { success: false, error: 'Conflict', message: 'The environment is busy. Please wait a moment and try again.' };
  // A second request at the same moment would still see the old status
  if (startingChanges.has(examId)) return busy;
  startingChanges.add(examId);
  try {
    const examInfo = await redisClient.getExamInfo(examId);
    if (!examInfo?.practice) {
      return { success: false, error: 'Not Found', message: 'Practice session not found' };
    }

    const keepsCluster = Boolean(examInfo.practice.machines) === Boolean(entry.machines);
    const problem = await vmService.findProblem(entry, !keepsCluster);
    if (problem) return problem;
    const data = await toPracticeData(entry);
    if (keepsCluster && !entry.machines) data.warmUpTimeInSeconds = WARM_UP.sameCluster;

    const status = await redisClient.getExamStatus(examId);
    if (status !== 'READY' || runningQuestionChecks.has(examId)) return busy;

    await redisClient.persistExamStatus(examId, 'PREPARING');
    await redisClient.persistExamInfo(examId, { ...data, createdAt: examInfo.createdAt, config: examInfo.config });

    // Runs in the background, the client polls the status
    jumphostService.prepareQuestion(examId, entry.questionId, { machines: entry.machines, nodeCount: keepsCluster ? undefined : PRACTICE_WORKER_NODES })
      .catch(error => logger.error(`Error preparing a question for ${examId}`, { error: error.message }));

    return { success: true, data: { id: examId, status: 'PREPARING' } };
  } catch (error) {
    logger.error('Error changing the practice question', { error: error.message });
    return { success: false, error: 'Failed to change the question', message: error.message };
  } finally {
    startingChanges.delete(examId);
  }
}

/**
 * Get the current active exam
 * @returns {Promise<Object>} Result object with success status and data
 */
async function getCurrentExam() {
  try {
    // Get the current exam ID
    const examId = await redisClient.getCurrentExamId();
    
    // based on the path include 
    if (!examId) {
      logger.info('No current exam is set');
      return {
        success: false,
        error: 'Not Found',
        message: 'No current exam is active'
      };
    }
    
    // Get exam information and status
    const examInfo = await redisClient.getExamInfo(examId);
    const examStatus = await redisClient.getExamStatus(examId);
    
    return {
      success: true,
      data: {
        id: examId,
        status: examStatus,
        info: examInfo
      }
    };
  } catch (error) {
    logger.error('Error retrieving current exam', { error: error.message });
    return {
      success: false,
      error: 'Failed to retrieve current exam',
      message: error.message
    };
  }
}

/**
 * Get exam assets
 * @param {string} examId - The exam ID
 * @returns {Promise<Object>} Result object with success status and data
 */
async function getExamAssets(examId) {
  try {
    // Check if exam exists in Redis
    const examInfo = await redisClient.getExamInfo(examId);
    
    if (!examInfo) {
      logger.error(`Exam not found with ID: ${examId}`);
      return {
        success: false,
        error: 'Not Found',
        message: 'Exam not found'
      };
    }
    
    // Placeholder implementation - will be implemented later
    return {
      success: true,
      data: {
        examId,
        assets: []
      }
    };
  } catch (error) {
    logger.error('Error retrieving exam assets', { error: error.message });
    return {
      success: false,
      error: 'Failed to retrieve exam assets',
      message: error.message
    };
  }
}

/**
 * Get exam questions
 * @param {string} examId - The exam ID
 * @returns {Promise<Object>} Result object with success status and data
 */
async function getExamQuestions(examId) {
  try {
    // Check if exam exists and get status
    const examStatus = await redisClient.getExamStatus(examId);
    const examInfo = await redisClient.getExamInfo(examId);
    
    if (!examStatus || !examInfo) {
      logger.error(`Exam not found with ID: ${examId}`);
      return {
        success: false,
        error: 'Not Found',
        message: 'Exam not found'
      };
    }
    
    // Get asset path from exam info
    const assetPath = examInfo.assetPath;
    if (!assetPath) {
      logger.error(`Asset path not found for exam: ${examId}`);
      return {
        success: false,
        error: 'Configuration Error',
        message: 'Exam asset path not defined'
      };
    }
    
    // Read the config.json file to find the questions.json path
    const configPath = path.join(process.cwd(), assetPath, 'config.json');
    
    if (!fs.existsSync(configPath)) {
      logger.error(`Config file not found at path: ${configPath}`);
      return {
        success: false,
        error: 'File Not Found',
        message: 'Exam configuration file not found'
      };
    }
    
    // Read and parse config.json
    const configData = fs.readFileSync(configPath, 'utf8');
    const config = JSON.parse(configData);
    
    // Get the questions file path from config
    const questionsFilePath = config.questions || 'assessment.json';
    const fullQuestionsPath = path.join(process.cwd(), assetPath, questionsFilePath);
    
    if (!fs.existsSync(fullQuestionsPath)) {
      logger.error(`Questions file not found at path: ${fullQuestionsPath}`);
      return {
        success: false,
        error: 'File Not Found',
        message: 'Exam questions file not found'
      };
    }
    
    // Read and parse questions.json
    const questionsData = fs.readFileSync(fullQuestionsPath, 'utf8');
    const questions = JSON.parse(questionsData);
    
    // A practice session has only one of the lab's questions
    if (examInfo.practice) {
      questions.questions = questions.questions.filter(q => String(q.id) === examInfo.practice.questionId);
    }

    logger.info(`Successfully retrieved questions for exam ${examId}`);
    
    return {
      success: true,
      data: {
        questions: questionService.addTitles(examInfo, config, questions.questions || [])
      }
    };
  } catch (error) {
    logger.error('Error retrieving exam questions', { error: error.message });
    return {
      success: false,
      error: 'Failed to retrieve exam questions',
      message: error.message
    };
  }
}

/**
 * Evaluate an exam
 * @param {string} examId - The exam ID
 * @param {Object} evaluationData - The evaluation data
 * @param {string} [userId] - Saves the result in this user's history
 * @returns {Promise<Object>} Result object with success status and data
 */
async function evaluateExam(examId, evaluationData, userId) {
  const started = {
    success: true,
    data: {
      examId,
      status: 'EVALUATING',
      message: 'Exam evaluation started'
    }
  };
  // Two at once would disturb each other, some scripts create test pods with fixed names
  if (runningEvaluations.has(examId)) return started;
  const progress = { done: 0, total: 0 };
  runningEvaluations.set(examId, progress);

  try {
    // Get exam data and question information
    const examInfo = await redisClient.getExamInfo(examId);
    if (!examInfo) {
      throw new Error(`Exam not found with ID: ${examId}`);
    }
    
    // Get exam questions data
    const questionsResponse = await getExamQuestions(examId);
    if (!questionsResponse.success) {
      throw new Error('Failed to get exam questions');
    }

    // Decides if getExamResult hands out a record for the browser's own history
    examInfo.savedInAccount = Boolean(userId);
    await redisClient.updateExamInfo(examId, examInfo);
    
    // Get assessment path information
    const assetPath = examInfo.assetPath;
    if (!assetPath) {
      throw new Error('Asset path not defined in exam info');
    }

    // Update exam status to EVALUATING
    await redisClient.updateExamStatus(examId, 'EVALUATING');
    progress.total = questionsResponse.data.questions.length;

    MetricService.sendMetrics(examId, {
      event: {
        examEvaluationState: 'EVALUATING'
      }
    });
    
    // Start evaluation asynchronously using Promise
    // This will happen in the background while the response is sent back to the client
    Promise.resolve().then(async () => {
      try {
        // Let a running question check finish first, some scripts create test pods with fixed names
        await runningQuestionChecks.get(examId);

        // Call the jumphost service to perform the evaluation
        const evaluation = await jumphostService.evaluateExamOnJumphost(examId, questionsResponse.data.questions, () => {
          progress.done += 1;
        });
        if (userId && evaluation.success) {
          await historyService.recordExam(userId, examInfo, evaluation.data);
        }
      } catch (error) {
        logger.error(`Error in async exam evaluation for exam ${examId}`, { error: error.message });
        // Update exam status to EVALUATION_FAILED
        await redisClient.updateExamStatus(examId, 'EVALUATION_FAILED');
      }
    }).finally(() => runningEvaluations.delete(examId));
    
    return started;
  } catch (error) {
    runningEvaluations.delete(examId);
    logger.error('Error starting exam evaluation', { error: error.message });
    return {
      success: false,
      error: 'Failed to start exam evaluation',
      message: error.message
    };
  }
}

/** @returns {Object|undefined} { done, total } in questions, while an exam is evaluated */
function getEvaluationProgress(examId) {
  const progress = runningEvaluations.get(examId);
  return progress?.total ? progress : undefined;
}

/**
 * Evaluate a single question while the exam is in progress
 * 
 * Leaves the exam status and the stored exam result untouched, so a question can
 * be checked any number of times before the exam is ended.
 * 
 * @param {string} examId - The exam ID
 * @param {string} questionId - The question ID
 * @param {string} [userId] - Saves the check in this user's history
 * @returns {Promise<Object>} Result object with success status and data
 */
async function evaluateQuestion(examId, questionId, userId) {
  try {
    // Read before the check, the session can move to another question while it runs
    const examInfo = await redisClient.getExamInfo(examId);
    const questionsResponse = await getExamQuestions(examId);
    if (!questionsResponse.success) {
      return questionsResponse;
    }

    const question = questionsResponse.data.questions.find(q => String(q.id) === String(questionId));
    if (!question) {
      return {
        success: false,
        error: 'Not Found',
        message: `Question ${questionId} not found`
      };
    }

    const status = await redisClient.getExamStatus(examId);
    if (!CHECKABLE_STATUSES.includes(status)) {
      return {
        success: false,
        error: 'Conflict',
        message: `Questions cannot be checked while the exam status is ${status}`
      };
    }

    if (runningQuestionChecks.has(examId)) {
      return {
        success: false,
        error: 'Conflict',
        message: 'Another question is still being checked. Please wait for it to finish.'
      };
    }

    const check = jumphostService.evaluateQuestionOnJumphost(question);
    runningQuestionChecks.set(examId, check.catch(() => {}));
    let evaluation;
    try {
      evaluation = await check;
    } finally {
      runningQuestionChecks.delete(examId);
    }

    // A script that never ran says nothing about the answer, so don't report it as wrong
    if (evaluation.executionErrors > 0) {
      return {
        success: false,
        error: 'Check failed',
        message: 'The checks could not be run on the exam environment. Please try again.'
      };
    }

    logger.info(`Question ${questionId} of exam ${examId} scored ${evaluation.score}/${evaluation.possibleScore}`);

    const checked = { questionId: question.id, score: evaluation.score, possibleScore: evaluation.possibleScore };
    if (userId) await historyService.recordCheck(userId, examInfo, checked);

    return {
      success: true,
      data: {
        examId,
        questionId: question.id,
        score: evaluation.score,
        possibleScore: evaluation.possibleScore,
        verificationResults: evaluation.questionResult.verificationResults,
        // Without an account, the browser saves it
        record: userId ? undefined : historyService.toCheck(examInfo, checked)
      }
    };
  } catch (error) {
    logger.error(`Error evaluating question ${questionId} of exam ${examId}`, { error: error.message });
    return {
      success: false,
      error: 'Failed to evaluate question',
      message: error.message
    };
  }
}

// Work that ends with the server, and what its sessions are afterwards
const INTERRUPTED_STATUSES = {
  CREATED: 'PREPARATION_FAILED',
  PREPARING: 'PREPARATION_FAILED',
  EVALUATING: 'EVALUATION_FAILED'
};

/** Run at the start of the server: nothing works on the open session any more, so it must not wait forever */
async function failInterruptedSession() {
  const examId = await redisClient.getCurrentExamId();
  if (!examId) return;
  const status = await redisClient.getExamStatus(examId);
  if (!(status in INTERRUPTED_STATUSES)) return;
  logger.warn(`Session ${examId} was interrupted while its status was ${status}`);
  await redisClient.updateExamStatus(examId, INTERRUPTED_STATUSES[status]);
}

/**
 * Get exam evaluation result
 * @param {string} examId - The exam ID
 * @returns {Promise<Object>} Result object with success status and data
 */
async function getExamResult(examId) {
  try {
    const result = await redisClient.getExamResult(examId);
    if (!result) {
      logger.warn(`No evaluation result found for exam ${examId}`);
      return {
        success: false,
        error: 'Not Found',
        message: 'Exam evaluation result not found'
      };
    }
    
    // When it was evaluated without an account, the browser saves it
    const examInfo = await redisClient.getExamInfo(examId);
    const isUnsaved = examInfo && !examInfo.practice && !examInfo.savedInAccount;

    return {
      success: true,
      data: isUnsaved ? { ...result, record: historyService.toExam(examInfo, result) } : result
    };
  } catch (error) {
    logger.error('Error retrieving exam result', { error: error.message });
    return {
      success: false,
      error: 'Failed to retrieve exam result',
      message: error.message
    };
  }
}

/**
 * End an exam. A second request for the same exam waits for the first and gets its result.
 * @param {string} examId - The exam ID
 * @returns {Promise<Object>} Result object with success status and data
 */
function endExam(examId) {
  if (!runningEnds.has(examId)) {
    runningEnds.set(examId, cleanUpExam(examId).finally(() => runningEnds.delete(examId)));
  }
  return runningEnds.get(examId);
}

async function cleanUpExam(examId) {
  try {
    // The cleanup is for the whole environment, so only the active exam can be ended
    const currentExamId = await redisClient.getCurrentExamId();
    
    if (currentExamId !== examId) {
      logger.warn(`Attempted to end exam ${examId} but current exam is ${currentExamId || 'not set'}`);
      return { success: false, error: 'Not Found', message: 'This session has already ended.' };
    }

    // Clean up the exam environment
    try {
      await jumphostService.cleanupExamEnvironment(examId);
      
      // Clear the current exam info 
      await redisClient.deleteCurrentExamId();
      await redisClient.deleteAllExamData(examId);
    } catch (cleanupError) {
      logger.error(`Error cleaning up exam environment for exam ${examId}`, {
        error: cleanupError.message
      });
      // Continue with ending the exam even if cleanup fails
    }
    
    logger.info(`Exam ${examId} completed`);
    
    return {
      success: true,
      data: {
        examId,
        status: 'COMPLETED',
        message: 'Exam completed successfully'
      }
    };
  } catch (error) {
    logger.error('Error ending exam', { error: error.message });
    return {
      success: false,
      error: 'Failed to end exam',
      message: error.message
    };
  }
}

module.exports = {
  createExam,
  createPractice,
  changePracticeQuestion,
  getCurrentExam,
  getExamAssets,
  getExamQuestions,
  evaluateExam,
  getEvaluationProgress,
  evaluateQuestion,
  endExam,
  failInterruptedSession,
  getExamResult
}; 