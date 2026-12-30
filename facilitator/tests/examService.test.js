/**
 * Tests of sessions and their evaluation. Run them with "npm test", they need no Redis
 * and no jumphost.
 */

const { test, describe, beforeEach, after } = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');

// --- An exam in a temporary folder ---

const startFolder = process.cwd();
const folder = fs.mkdtempSync(path.join(os.tmpdir(), 'exam-service-'));
const write = (file, content) => {
  fs.mkdirSync(path.dirname(path.join(folder, file)), { recursive: true });
  fs.writeFileSync(path.join(folder, file), typeof content === 'string' ? content : JSON.stringify(content));
};
const step = (id, weightage) => ({ id, description: `Step ${id}`, verificationScriptFile: `q_${id}.sh`, weightage });
const LAB = { id: 'cka-001', name: 'Lab', category: 'CKA', assetPath: 'assets/exams/cka/001' };

write('assets/exams/labs.json', { labs: [LAB, { ...LAB, id: 'broken', assetPath: 'assets/exams/none' }, { ...LAB, id: 'single', practiceOnly: true }] });
write('assets/exams/cka/001/config.json', { lab: 'cka-001', questions: 'assessment.json', answers: 'assets/exams/cka/001/answers.md' });
write('assets/exams/cka/001/assessment.json', { questions: [
  { id: '1', question: 'Create a Pod.', concepts: ['pods'], verification: [step('1', 2), step('2', 3)] },
  { id: '2', question: 'Create a Service.', concepts: ['services'], title: 'Own title', topic: 'Own topic', verification: [step('3', 5)] },
  { id: '3', question: 'Create a Job.', concepts: ['jobs'], verification: [step('4', 1)] }
] });
write('assets/exams/cka/001/answers.md', '## Question 1: Title from the answers\n\nkubectl run\n');
process.chdir(folder);
after(() => {
  process.chdir(startFolder);
  fs.rmSync(folder, { recursive: true });
});

// --- Stand-ins for Redis and the jumphost ---

let redis = {};
let commands = [];
let answer; // Gives the result of a command

// Answers later, like the real ones, so simultaneous requests really overlap
const later = action => async (...args) => {
  await new Promise(resolve => setImmediate(resolve));
  return action(...args);
};

function replaceModule(file, exports) {
  const id = require.resolve(file);
  require.cache[id] = { id, filename: id, loaded: true, exports };
}

const saveInfo = later((id, info) => { redis[`info ${id}`] = JSON.stringify(info); });
const saveStatus = later((id, status) => { redis[`status ${id}`] = status; });
replaceModule('../src/utils/logger', { info() {}, warn() {}, error() {}, debug() {}, http() {} });
replaceModule('../src/utils/redisClient', {
  getCurrentExamId: later(() => redis.current || null),
  setCurrentExamId: later(id => { redis.current = id; }),
  claimCurrentExamId: later(id => {
    if (redis.current) return false;
    redis.current = id;
    return true;
  }),
  deleteCurrentExamId: later(() => { delete redis.current; }),
  deleteAllExamData: later(id => ['info', 'status', 'result'].forEach(name => delete redis[`${name} ${id}`])),
  getExamInfo: later(id => (redis[`info ${id}`] ? JSON.parse(redis[`info ${id}`]) : null)),
  persistExamInfo: saveInfo,
  updateExamInfo: saveInfo,
  getExamStatus: later(id => redis[`status ${id}`] || null),
  persistExamStatus: saveStatus,
  updateExamStatus: saveStatus,
  getExamResult: later(id => redis[`result ${id}`] || null),
  persistExamResult: later((id, result) => { redis[`result ${id}`] = result; })
});
replaceModule('../src/services/metricService', { sendMetrics: async () => {} });
replaceModule('../src/services/historyService', { recordExam: async () => {}, recordCheck: async () => {}, toCheck: () => 'record', toExam: () => 'record' });
replaceModule('../src/services/remoteDesktopService', { restartVncSession: async () => {} });
replaceModule('../src/services/sshService', {
  executeCommand: later(command => {
    commands.push(command);
    return answer(command);
  })
});

const examService = require('../src/services/examService');
const questionService = require('../src/services/questionService');

const PASSED = { exitCode: 0, stdout: '', stderr: '' };
const FAILED = { exitCode: 1, stdout: '', stderr: '' };
const countOf = pattern => commands.filter(command => pattern.test(command)).length;

async function until(condition) {
  for (let i = 0; i < 500; i += 1) {
    if (condition()) return;
    await new Promise(resolve => setImmediate(resolve));
  }
  assert.fail('It never happened');
}

async function startExam() {
  const { data } = await examService.createExam({ id: 'cka-001' });
  await until(() => redis[`status ${data.id}`] === 'READY');
  return data.id;
}

beforeEach(() => {
  redis = {};
  commands = [];
  answer = () => PASSED;
});

describe('createExam', () => {
  test('creates one session when several requests come at once', async () => {
    const results = await Promise.all([1, 2, 3].map(() => examService.createExam({ id: 'cka-001' })));
    const created = results.filter(result => result.success);
    assert.equal(created.length, 1);
    results.filter(result => !result.success).forEach(result => {
      assert.equal(result.error, 'Exam already exists');
      assert.equal(result.currentExamId, created[0].data.id);
    });
    await until(() => redis[`status ${redis.current}`] === 'READY');
    assert.equal(countOf(/^prepare-exam-env/), 1);
    // The others leave nothing behind
    assert.equal(Object.keys(redis).filter(key => key.startsWith('info ')).length, 1);
  });

  test('refuses a second session', async () => {
    const id = await startExam();
    const second = await examService.createExam({ id: 'cka-001' });
    assert.deepEqual([second.success, second.currentExamId], [false, id]);
  });
});

describe('createExam takes only the exam and its options from the request', () => {
  const infoOf = id => JSON.parse(redis[`info ${id}`]);

  test('ignores other fields', async () => {
    const { data } = await examService.createExam({
      ...LAB, name: 'Other', assetPath: 'assets/other', config: { workerNodes: 9 }, events: { examStartTime: 1 }, practice: { id: 'x', questionId: '2' }, userAgent: 'Browser', noTimeLimit: true
    });
    await until(() => redis[`status ${data.id}`] === 'READY');
    const info = infoOf(data.id);
    assert.deepEqual([info.name, info.assetPath, info.config.lab, info.config.workerNodes], [LAB.name, LAB.assetPath, 'cka-001', undefined]);
    assert.deepEqual([info.events, info.practice], [undefined, undefined]);
    assert.deepEqual([info.userAgent, info.noTimeLimit], ['Browser', true]);
    assert.deepEqual(commands, [`prepare-exam-env 1 ${data.id}`]);
  });

  test('has a time limit unless noTimeLimit is true', async () => {
    for (const noTimeLimit of [undefined, false, 'yes', 1]) {
      redis = {};
      const { data } = await examService.createExam({ id: 'cka-001', noTimeLimit, userAgent: { a: 1 } });
      assert.equal(infoOf(data.id).noTimeLimit, false);
      assert.equal(infoOf(data.id).userAgent, undefined);
      await until(() => redis[`status ${data.id}`] === 'READY');
    }
  });

  test('does not find an exam that is missing, unknown or only for practice', async () => {
    for (const id of [undefined, null, 'nope', 'single', 5, ['cka-001'], {}]) {
      assert.equal((await examService.createExam({ id })).error, 'Not Found');
    }
    assert.deepEqual([redis, commands], [{}, []]);
  });
});

describe('endExam', () => {
  const cleanups = () => countOf(/^cleanup-exam-env/);
  const NOT_FOUND = { success: false, error: 'Not Found', message: 'This session has already ended.' };

  test('cleans up and removes the session', async () => {
    const id = await startExam();
    const result = await examService.endExam(id);
    assert.deepEqual([result.success, result.data.examId, result.data.status], [true, id, 'COMPLETED']);
    assert.equal(cleanups(), 1);
    assert.deepEqual(redis, {});
  });

  test('leaves the running session alone when another one is meant', async () => {
    const first = await startExam();
    await examService.endExam(first);
    const second = await startExam();
    const before = { ...redis };
    assert.deepEqual(await examService.endExam(first), NOT_FOUND);
    assert.deepEqual(await examService.endExam('unknown'), NOT_FOUND);
    assert.equal(cleanups(), 1);
    assert.deepEqual(redis, before);
    assert.equal(redis.current, second);
  });

  test('says so when there is no session', async () => {
    assert.deepEqual(await examService.endExam('exam-1'), NOT_FOUND);
    assert.deepEqual(commands, []);
  });

  test('cleans up once for simultaneous requests', async () => {
    const id = await startExam();
    const results = await Promise.all([1, 2, 3].map(() => examService.endExam(id)));
    results.forEach(result => assert.equal(result.data.status, 'COMPLETED'));
    assert.equal(cleanups(), 1);
    assert.deepEqual(await examService.endExam(id), NOT_FOUND);
  });

  test('ends the session even when the cleanup fails', async () => {
    const id = await startExam();
    answer = () => { throw new Error('Connection refused'); };
    const result = await examService.endExam(id);
    assert.equal(result.success, true);
    assert.equal(redis.current, undefined);
    // A new one can start
    answer = () => PASSED;
    await startExam();
  });
});

describe('failInterruptedSession', () => {
  const EXPECTED = {
    CREATED: 'PREPARATION_FAILED',
    PREPARING: 'PREPARATION_FAILED',
    EVALUATING: 'EVALUATION_FAILED',
    READY: 'READY',
    EVALUATED: 'EVALUATED',
    PREPARATION_FAILED: 'PREPARATION_FAILED',
    EVALUATION_FAILED: 'EVALUATION_FAILED',
    CLEANING_UP: 'CLEANING_UP'
  };
  Object.entries(EXPECTED).forEach(([before, after]) => {
    test(`changes ${before} to ${after}`, async () => {
      redis = { current: 'exam-1', 'status exam-1': before };
      await examService.failInterruptedSession();
      assert.equal(redis['status exam-1'], after);
    });
  });

  test('does nothing without a session', async () => {
    await examService.failInterruptedSession();
    assert.deepEqual(redis, {});
  });
});

describe('evaluateExam', () => {
  test('runs every script once when two requests come at once', async () => {
    const id = await startExam();
    const results = await Promise.all([examService.evaluateExam(id), examService.evaluateExam(id)]);
    assert.deepEqual(results.map(result => result.data.status), ['EVALUATING', 'EVALUATING']);
    await until(() => redis[`status ${id}`] === 'EVALUATED');
    assert.equal(countOf(/validation/), 4);
  });

  test('can be repeated afterwards, with a new result', async () => {
    const id = await startExam();
    await examService.evaluateExam(id);
    await until(() => redis[`status ${id}`] === 'EVALUATED');
    assert.equal(redis[`result ${id}`].percentageScore, 100);
    answer = () => FAILED;
    // The first evaluation ends a moment after its status changes
    await until(() => !examService.getEvaluationProgress(id));
    await examService.evaluateExam(id);
    await until(() => redis[`result ${id}`].percentageScore === 0);
  });

  test('tells how many questions are done, only while it runs', async () => {
    const id = await startExam();
    assert.equal(examService.getEvaluationProgress(id), undefined);
    const seen = [];
    answer = () => {
      seen.push({ ...examService.getEvaluationProgress(id) });
      return PASSED;
    };
    await examService.evaluateExam(id);
    await until(() => redis[`status ${id}`] === 'EVALUATED');
    assert.deepEqual(seen, [{ done: 0, total: 3 }, { done: 0, total: 3 }, { done: 1, total: 3 }, { done: 2, total: 3 }]);
    await until(() => examService.getEvaluationProgress(id) === undefined);
  });

  test('gives 0% when every script ran and failed', async () => {
    const id = await startExam();
    answer = () => FAILED;
    await examService.evaluateExam(id);
    await until(() => redis[`status ${id}`] === 'EVALUATED');
    assert.deepEqual([redis[`result ${id}`].totalScore, redis[`result ${id}`].totalPossibleScore], [0, 11]);
  });

  ['q_1', 'q_3'].forEach(script => {
    test(`gives no score when a script cannot run (${script}), and can be repeated`, async () => {
      const id = await startExam();
      answer = command => {
        if (command.includes(script)) throw new Error('The connection was lost before the command finished');
        return PASSED;
      };
      await examService.evaluateExam(id);
      await until(() => redis[`status ${id}`] === 'EVALUATION_FAILED');
      assert.equal(redis[`result ${id}`], undefined);
      // The questions after it are not run
      assert.equal(countOf(/q_4/), 0);

      await until(() => !examService.getEvaluationProgress(id));
      answer = () => PASSED;
      await examService.evaluateExam(id);
      await until(() => redis[`status ${id}`] === 'EVALUATED');
      assert.equal(redis[`result ${id}`].percentageScore, 100);
    });
  });

  test('keeps the older result when a later evaluation fails', async () => {
    const id = await startExam();
    await examService.evaluateExam(id);
    await until(() => redis[`status ${id}`] === 'EVALUATED');
    await until(() => !examService.getEvaluationProgress(id));
    answer = () => { throw new Error('Connection refused'); };
    await examService.evaluateExam(id);
    await until(() => redis[`status ${id}`] === 'EVALUATION_FAILED');
    assert.equal(redis[`result ${id}`].percentageScore, 100);
  });

  test('fails for an unknown exam, and leaves no status or progress behind', async () => {
    assert.equal((await examService.evaluateExam('nope')).success, false);
    assert.equal(redis['status nope'], undefined);
    assert.equal(examService.getEvaluationProgress('nope'), undefined);
  });
});

describe('evaluateQuestion', () => {
  test('gives the score of the steps', async () => {
    const id = await startExam();
    answer = command => (command.includes('q_2') ? FAILED : PASSED);
    const { data } = await examService.evaluateQuestion(id, '1');
    assert.deepEqual([data.score, data.possibleScore, data.record], [2, 5, 'record']);
    assert.deepEqual(data.verificationResults.map(result => result.validAnswer), [true, false]);
  });

  test('gives an error instead of a score when a script could not run', async () => {
    const id = await startExam();
    answer = command => {
      if (command.includes('q_2')) throw new Error('The connection was lost before the command finished');
      return PASSED;
    };
    const result = await examService.evaluateQuestion(id, '1');
    assert.equal(result.success, false);
    assert.equal(result.error, 'Check failed');
    assert.equal(result.data, undefined);
    assert.equal(redis[`status ${id}`], 'READY');
  });
});

describe('questions', () => {
  test('are found by their full ID, and only by text', () => {
    assert.equal(questionService.findQuestion('cka-001-1').summary.title, 'Title from the answers');
    [undefined, null, 5, ['cka-001-1'], {}, { toString: 1 }, 'cka-001-9', 'cka-001-', 'nope-1', ''].forEach(id => {
      assert.equal(questionService.findQuestion(id), undefined);
    });
  });

  test('have a title and a topic, their own or one from the answers and concepts', async () => {
    const id = await startExam();
    const { data } = await examService.getExamQuestions(id);
    assert.deepEqual(data.questions.map(({ title, topic }) => [title, topic]), [
      ['Title from the answers', 'Workloads'],
      ['Own title', 'Own topic'],
      ['Lab, question 3', 'Workloads']
    ]);
  });

  test('are counted in the list of exams, and a broken exam does not hide the others', () => {
    assert.deepEqual(questionService.listExams().map(({ id, questionCount }) => [id, questionCount]), [['cka-001', 3], ['broken', undefined]]);
  });
});
