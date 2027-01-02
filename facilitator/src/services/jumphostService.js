/**
 * Jumphost Service
 * 
 * This service handles SSH connections to the jumphost for exam environment
 * preparation and cleanup operations. It provides two main functionalities:
 * 1. Setting up the exam environment (prepare-exam-env)
 * 2. Cleaning up the exam environment after the exam is completed
 * 3. Evaluating exam by running verification scripts
 */

const sshService = require('./sshService');
const redisClient = require('../utils/redisClient');
const logger = require('../utils/logger');
const remoteDesktopService = require('./remoteDesktopService');
const MetricService = require('./metricService');
const vmService = require('./vmService');
const config = require('../config');

// The setups that are running or have failed, by exam ID. The scripts name the step
// they start with a line like "STEP cluster" or "STEP question 3 20". A line like
// "PROBLEM There is not enough memory." says what the user can do about a failure.
const setups = new Map();

function startStep(setup, name, done, total) {
  const step = setup.steps.find(candidate => candidate.name === name);
  if (!step) return;
  step.startedAt ??= Date.now();
  Object.assign(setup, { current: setup.steps.indexOf(step), done, total });
}

/**
 * Follow the steps of a setup
 * @param {string} examId - The exam ID
 * @param {string[]} names - All steps, in their order. The first one starts now.
 * @returns {Function} Reads the steps from the output of the script
 */
function followSetup(examId, names) {
  const setup = { steps: names.map(name => ({ name })), current: 0 };
  setups.set(examId, setup);
  startStep(setup, names[0]);
  let rest = '';
  return output => {
    const lines = (rest + output).split('\n');
    rest = lines.pop(); // Not complete yet
    lines.forEach(line => {
      if (line.startsWith('PROBLEM ')) setup.problem = line.slice('PROBLEM '.length);
      const [, name, done, total] = line.match(/^STEP (\w+)(?: (\d+) (\d+))?$/) || [];
      if (name) startStep(setup, name, done && Number(done), total && Number(total));
    });
  };
}

/**
 * Get how far the setup of an environment is
 * @param {string} examId - The exam ID
 * @returns {Object|undefined} { steps: [{ name, seconds }], current, done, total, problem }. "current" is the
 *   index of the running step, or of the one that failed. "done" and "total" count the parts of it.
 */
function getSetup(examId) {
  const setup = setups.get(examId);
  if (!setup) return undefined;
  const { steps, current, done, total, problem } = setup;
  return {
    steps: steps.map(({ name, startedAt }, index) => {
      if (!startedAt) return { name };
      const end = steps.slice(index + 1).find(step => step.startedAt)?.startedAt || Date.now();
      return { name, seconds: Math.round((end - startedAt) / 1000) };
    }),
    current,
    done,
    total,
    problem
  };
}

/** The steps of starting a cluster and preparing it, in their order */
async function listSteps(questionId, machines) {
  if (!machines) return ['cluster', 'connect', ...(questionId ? ['clean'] : []), 'question'];
  // The first start of the virtual machines also makes them
  const { prepared } = await vmService.getStatus();
  return [...(prepared[machines] ? [] : ['prepare']), 'machines', 'question'];
}

/**
 * Prepare the exam environment on the jumphost
 * 
 * This method executes the "prepare-exam-env" command on the jumphost
 * to set up the required number of nodes for the exam. It also updates
 * the exam status in Redis to reflect the preparation process.
 * 
 * @param {string} examId - The ID of the exam to prepare
 * @param {number} nodeCount - The number of nodes to prepare (default: 1)
 * @param {string} questionId - Prepare only this question, for practice (default: all)
 * @param {string} machines - State of the virtual machines, when the question needs them
 * @returns {Promise<Object>} Result object with success status and data
 */
async function setupExamEnvironment(examId, nodeCount = 1, questionId = '', machines = '') {
  const readSteps = followSetup(examId, ['desktop', ...await listSteps(questionId, machines)]);
  try {
    // Update exam status to PREPARING
    await redisClient.persistExamStatus(examId, 'PREPARING');
    logger.info(`Started preparing environment for exam ${examId} with ${nodeCount} nodes`);
    
    //restart vnc session
    await remoteDesktopService.restartVncSession();

    // The session can end while the desktop restarts. Then its cluster must not be set up.
    if (await redisClient.getExamStatus(examId) !== 'PREPARING') {
      return { success: false, error: 'The session ended before its environment was prepared' };
    }

    // Execute the prepare-exam-env command on the jumphost
    const command = `prepare-exam-env ${nodeCount} ${examId} ${questionId} ${machines}`.trim();
    
    logger.info(`Executing command on jumphost: ${command}`);
    const result = await sshService.executeCommand(command, undefined, readSteps);
    
    logger.info('Command : prepare-exam-env, host: jumphost, result', { exitCode: result.exitCode });
    logger.info(result.stdout);

    if (result.exitCode !== 0) {
      logger.error('Failed to prepare exam environment', {
        stdout: result.stdout,
        stderr: result.stderr,
        exitCode: result.exitCode
      });
      
      await redisClient.persistExamStatus(examId, 'PREPARATION_FAILED');
      MetricService.sendMetrics(examId, {
        event: {
          examLabState: 'PREPARATION_FAILED'
        }
      });
      
      return {
        success: false,
        error: 'Failed to prepare exam environment',
        details: {
          stdout: result.stdout,
          stderr: result.stderr,
          exitCode: result.exitCode
        }
      };
    }
    
    // Update exam status to READY
    await redisClient.persistExamStatus(examId, 'READY');
    setups.delete(examId);
    logger.info(`Successfully prepared environment for exam ${examId}`);
    MetricService.sendMetrics(examId, {
      event: {
        examLabState: 'READY'
      }
    });
    
    return {
      success: true,
      message: 'Exam environment prepared successfully',
      details: {
        stdout: result.stdout
      }
    };
  } catch (error) {
    logger.error('Error preparing exam environment', { error: error.message });
    
    // Update exam status to PREPARATION_FAILED
    await redisClient.persistExamStatus(examId, 'PREPARATION_FAILED');
    
    return {
      success: false,
      error: 'Error preparing exam environment',
      message: error.message
    };
  }
}

/**
 * Prepare a question in a running practice session
 *
 * Removes everything left over from the question before it. Updates the exam
 * status, so the caller can follow the progress there.
 *
 * @param {string} examId - The ID of the practice session
 * @param {string} questionId - The question to prepare
 * @param {Object} [options]
 * @param {string} [options.machines] - State of the virtual machines, when the question needs them
 * @param {number} [options.nodeCount] - Replace the cluster with one of the other kind. Without it, the
 *   question before had the same kind, and the cluster stays.
 */
async function prepareQuestion(examId, questionId, { machines = '', nodeCount } = {}) {
  const steps = await listSteps(questionId, machines);
  const readSteps = followSetup(examId, nodeCount ? steps : steps.filter(step => step !== 'cluster'));
  const command = nodeCount ? `prepare-exam-env ${nodeCount} ${examId} ${questionId} ${machines}` : `prepare-question-env ${examId} ${questionId} ${machines}`;
  let status = 'PREPARATION_FAILED';
  try {
    const result = await sshService.executeCommand(command.trim(), undefined, readSteps);
    if (result.exitCode === 0) {
      status = 'READY';
    } else {
      logger.error(`Failed to prepare question ${questionId}`, { exitCode: result.exitCode, stderr: result.stderr });
    }
  } catch (error) {
    logger.error(`Error preparing question ${questionId}`, { error: error.message });
  }
  await redisClient.persistExamStatus(examId, status);
  if (status === 'READY') setups.delete(examId);
}

/**
 * Remove what the user left on the desktop and on the terminal machine
 *
 * Never throws. The desktop is reset once more before the next session.
 */
async function resetUserMachines() {
  const results = await Promise.allSettled([
    remoteDesktopService.restartVncSession(),
    sshService.executeCommand('/usr/local/bin/reset-terminal', config.remoteTerminal)
  ]);
  results.filter(result => result.status === 'rejected').forEach(result => {
    logger.error('Failed to reset a machine of the user', { error: result.reason.message });
  });
}

/**
 * Clean up the exam environment on the jumphost
 * 
 * This method executes the cleanup command on the jumphost to clean up
 * resources used by the exam. It also updates the exam status in Redis.
 * 
 * @param {string} examId - The ID of the exam to clean up
 * @returns {Promise<Object>} Result object with success status and data
 */
async function cleanupExamEnvironment(examId) {
  setups.delete(examId);
  try {
    // Update exam status to CLEANING_UP
    await redisClient.persistExamStatus(examId, 'CLEANING_UP');
    logger.info(`Started cleaning up environment for exam ${examId}`);

    // Execute the cleanup command on the jumphost
    // Assuming a cleanup script exists on the jumphost
    const command = 'cleanup-exam-env';
    
    logger.info(`Executing command on jumphost: ${command}`);
    const [result] = await Promise.all([sshService.executeCommand(command), resetUserMachines()]);

    logger.info('Command : cleanup-exam-env, host: jumphost, result', { exitCode: result.exitCode });
    logger.info(result.stdout);


    if (result.exitCode !== 0) {
      logger.error('Failed to clean up exam environment', {
        stdout: result.stdout,
        stderr: result.stderr,
        exitCode: result.exitCode
      });

      MetricService.sendMetrics(examId, {
        event: {
          cleanupLabState: 'CLEANUP_FAILED'
        }
      });
      
      await redisClient.persistExamStatus(examId, 'CLEANUP_FAILED');
      
      return {
        success: false,
        error: 'Failed to clean up exam environment',
        details: {
          stdout: result.stdout,
          stderr: result.stderr,
          exitCode: result.exitCode
        }
      };
    }
    
    // Update exam status to COMPLETED
    await redisClient.persistExamStatus(examId, 'COMPLETED');
    logger.info(`Successfully cleaned up environment for exam ${examId}`);
    MetricService.sendMetrics(examId, {
      event: {
        cleanupLabState: 'COMPLETED'
      }
    });
    return {
      success: true,
      message: 'Exam environment cleaned up successfully',
      details: {
        stdout: result.stdout
      }
    };
  } catch (error) {
    logger.error('Error cleaning up exam environment', { error: error.message });
    
    // Update exam status to CLEANUP_FAILED
    await redisClient.persistExamStatus(examId, 'CLEANUP_FAILED');
    
    return {
      success: false,
      error: 'Error cleaning up exam environment',
      message: error.message
    };
  }
}

/**
 * Evaluate a single question by running its verification scripts on the jumphost
 * 
 * Used both by the full exam evaluation and by the per-question check, so a
 * question is always scored the same way. It does not touch the exam status or
 * the stored exam result.
 * 
 * @param {Object} question - Question with verification steps
 * @returns {Promise<Object>} The question result, its score and possible score, and
 *   executionErrors: how many scripts could not be run at all (scored as failed)
 */
async function evaluateQuestionOnJumphost(question) {
  logger.info(`Evaluating question ${question.id}`);

  const verificationResults = [];
  let score = 0;
  let possibleScore = 0;
  let executionErrors = 0;

  for (const verification of question.verification || []) {
    const weightage = parseInt(verification.weightage, 10);
    possibleScore += weightage;
    let isValid = false;

    try {
      // The script is located on the jumphost at the specified path
      const scriptPath = `/tmp/exam-assets/scripts/validation/${verification.verificationScriptFile}`;

      // Add KUBECONFIG environment variable to ensure all verifications use the correct kube config
      const result = await sshService.executeCommand(
        `export KUBECONFIG=/home/candidate/.kube/kubeconfig && ${scriptPath}`
      );
      isValid = result.exitCode === 0;

      // Log the script output for debugging, it is not included in the response
      const logData = { stdout: result.stdout, exitCode: result.exitCode };
      if (!isValid) {
        logData.stderr = result.stderr;
      }
      logger.info(`Verification ${verification.id} for question ${question.id}: ${isValid ? 'PASSED' : 'FAILED'}`, logData);
    } catch (error) {
      executionErrors += 1;
      logger.error(`Error executing verification script for question ${question.id}`, {
        error: error.message, verification: verification.id
      });
    }

    const verificationScore = isValid ? weightage : 0;
    score += verificationScore;
    verificationResults.push({
      id: verification.id,
      description: verification.description,
      validAnswer: isValid,
      weightage,
      score: verificationScore
    });
  }

  return {
    questionResult: {
      id: question.id,
      namespace: question.namespace,
      question: question.question,
      concepts: question.concepts || [],
      verificationResults
    },
    score,
    possibleScore,
    executionErrors
  };
}

/**
 * Evaluate exam by running verification scripts on jumphost
 * 
 * This method executes verification scripts for each question and its steps
 * to validate student solutions. It updates the exam status during evaluation
 * and stores the final results in Redis. When a script could not be run at all, the
 * evaluation stops as EVALUATION_FAILED and stores nothing. It can be started again.
 * 
 * @param {string} examId - The ID of the exam to evaluate
 * @param {Array} questions - Array of questions with verification steps
 * @param {Function} [onQuestionDone] - Called after each question
 * @returns {Promise<Object>} Result object with evaluation data
 */
async function evaluateExamOnJumphost(examId, questions, onQuestionDone = () => {}) {
  try {
    let totalScore = 0;
    let totalPossibleScore = 0;
    const evaluationResults = [];

    //log number of questions 
    logger.info(`Number of questions to evaluate: ${questions.length}`);
    
    // Process each question
    for (const question of questions) {
      const { questionResult, score, possibleScore, executionErrors } = await evaluateQuestionOnJumphost(question);
      // A script that never ran says nothing about the answer, so there is no fair score
      if (executionErrors > 0) {
        throw new Error(`${executionErrors} checks of question ${question.id} could not be run`);
      }
      totalScore += score;
      totalPossibleScore += possibleScore;
      evaluationResults.push(questionResult);
      onQuestionDone();
    }

    // Calculate percentage score
    const percentageScore = totalPossibleScore > 0 ? 
      Math.round((totalScore / totalPossibleScore) * 100) : 0;

    // Assign rank based on percentage score
    let rank = 'low';
    if (percentageScore >= 80) {
      rank = 'high';
    } else if (percentageScore >= 60) {
      rank = 'medium';
    }

    // Prepare final evaluation result
    const finalResult = {
      examId,
      status: 'EVALUATED',
      totalScore,
      totalPossibleScore,
      percentageScore,
      rank,
      evaluationResults,
      completedAt: new Date().toISOString()
    };

    // Store result in Redis using the new persistExamResult method
    await redisClient.persistExamResult(examId, finalResult);
    
    // Update exam status to EVALUATED
    await redisClient.updateExamStatus(examId, 'EVALUATED');
    
    logger.info(`Exam ${examId} evaluation completed with score: ${percentageScore}%`);
    
    MetricService.sendMetrics(examId, {
      event: {
        examEvaluationState: 'EVALUATED',
        data:{
          totalScore,
          percentageScore,
        }
      }
    });

    return {
      success: true,
      data: finalResult
    };
  } catch (error) {
    logger.error(`Error in exam evaluation for exam ${examId}`, { error: error.message });
    // Update exam status to EVALUATION_FAILED
    await redisClient.updateExamStatus(examId, 'EVALUATION_FAILED');

    MetricService.sendMetrics(examId, {
      event: {
        examEvaluationState: 'EVALUATION_FAILED',
      }
    });
    return {
      success: false,
      error: 'Evaluation failed',
      message: error.message
    };
  }
}

module.exports = {
  setupExamEnvironment,
  prepareQuestion,
  getSetup,
  cleanupExamEnvironment,
  evaluateQuestionOnJumphost,
  evaluateExamOnJumphost
}; 