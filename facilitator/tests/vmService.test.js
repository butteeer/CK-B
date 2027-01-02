/**
 * Tests of questions that need virtual machines. Run them with "npm test", they need no
 * virtual machines, no Redis and no jumphost.
 */

const { test, describe, beforeEach, afterEach, after } = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');

// --- One question for containers, and three for virtual machines ---

const startFolder = process.cwd();
const folder = fs.mkdtempSync(path.join(os.tmpdir(), 'vm-service-'));
const write = (file, content) => {
  fs.mkdirSync(path.dirname(path.join(folder, file)), { recursive: true });
  fs.writeFileSync(path.join(folder, file), typeof content === 'string' ? content : JSON.stringify(content));
};
const question = (id, more) => ({ id, title: `Title ${id}`, question: `Secret task ${id}`, concepts: ['nodes'], verification: [], ...more });
write('assets/exams/labs.json', { labs: [{ id: 'practice-010', name: 'Lab', category: 'CKA', assetPath: 'assets/exams/practice/010', practiceOnly: true, warmUpTimeInSeconds: 60 }] });
write('assets/exams/practice/010/config.json', { questions: 'assessment.json', answers: 'assets/exams/practice/010/answers.md' });
write('assets/exams/practice/010/assessment.json', { questions: [
  question('1'),
  question('2', { needs: 'vm' }),
  question('3', { needs: 'vm', start: 'upgrade' }),
  question('4', { needs: 'vm', start: 'ready; rm -rf /' }),
  question('5', { needs: 'something else', start: 'upgrade' })
] });
write('assets/exams/practice/010/answers.md', '## Question 2: Title\n\nSecret solution\n');
process.chdir(folder);
after(() => {
  process.chdir(startFolder);
  fs.rmSync(folder, { recursive: true });
});

// --- Stand-ins for Redis, the jumphost and the virtual machines ---

let redis = {};
let commands = [];
let output = [];
let machines = null; // What the service answers, null when there is none
let finish = () => {};

const later = action => async (...args) => {
  await new Promise(resolve => setImmediate(resolve));
  return action(...args);
};

function replaceModule(file, exports) {
  const id = require.resolve(file);
  require.cache[id] = { id, filename: id, loaded: true, exports };
}

replaceModule('../src/utils/logger', { info() {}, warn() {}, error() {}, debug() {}, http() {} });
replaceModule('../src/utils/redisClient', {
  getCurrentExamId: later(() => redis.current || null),
  claimCurrentExamId: later(id => {
    if (redis.current) return false;
    redis.current = id;
    return true;
  }),
  deleteAllExamData: later(() => {}),
  getExamInfo: later(id => (redis[`info ${id}`] ? JSON.parse(redis[`info ${id}`]) : null)),
  persistExamInfo: later((id, info) => { redis[`info ${id}`] = JSON.stringify(info); }),
  getExamStatus: later(id => redis[`status ${id}`] || null),
  persistExamStatus: later((id, status) => { redis[`status ${id}`] = status; })
});
replaceModule('../src/services/metricService', { sendMetrics: async () => {} });
replaceModule('../src/services/historyService', {});
replaceModule('../src/services/remoteDesktopService', { restartVncSession: async () => {} });
replaceModule('../src/services/sshService', {
  executeCommand: async (command, target, onOutput) => {
    commands.push(command);
    output.forEach(line => onOutput(`${line}\n`));
    await finish();
    return { exitCode: output.some(line => line.startsWith('PROBLEM')) ? 1 : 0, stdout: '', stderr: '' };
  }
});

const realFetch = global.fetch;
global.fetch = async () => {
  if (!machines) throw new Error('getaddrinfo ENOTFOUND vm-cluster');
  return { ok: true, json: async () => machines };
};
after(() => { global.fetch = realFetch; });

const controller = require('../src/controllers/practiceController');
const jumphostService = require('../src/services/jumphostService');

const READY = { available: true, reason: null, message: null, prepared: { ready: true, upgrade: false, empty: true } };
const NO_MEMORY = { ...READY, available: false, reason: 'memory', message: 'Not enough memory.' };
const NO_KVM = { ...READY, available: false, reason: 'virtualization', message: 'Turned off in the BIOS.' };

/** Call a function of the controller. Returns { code, body }. */
async function call(action, { params = {}, query = {}, body = {} } = {}) {
  const answer = { code: 200 };
  const res = {
    status(code) {
      answer.code = code;
      return res;
    },
    json(data) {
      answer.body = JSON.parse(JSON.stringify(data));
      return res;
    }
  };
  await controller[action]({ params, query, body }, res);
  return answer;
}

async function until(condition) {
  for (let i = 0; i < 500; i += 1) {
    if (condition()) return;
    await new Promise(resolve => setImmediate(resolve));
  }
  assert.fail('It never happened');
}

const start = (id, environment) => call('startPractice', { body: { questionId: `practice-010-${id}`, environment } });
const change = (examId, id, environment) => call('changeQuestion', { params: { examId }, body: { questionId: `practice-010-${id}`, environment } });

async function startReady(id, environment) {
  const { body } = await start(id, environment);
  await until(() => redis[`status ${body.id}`] === 'READY');
  return body.id;
}

beforeEach(() => {
  redis = {};
  commands = [];
  output = [];
  machines = READY;
  finish = () => {};
});
afterEach(() => assert.ok(commands.every(command => /^[\w -]+$/.test(command)), 'Only plain words go to the shell'));

describe('locked questions', () => {
  for (const environment of [undefined, 'containers', 'VM', ['vm', 'vm']]) {
    test(`are listed without their text when the choice is ${JSON.stringify(environment)}`, async () => {
      const { body } = await call('listQuestions', { query: { environment } });
      assert.deepEqual(body.map(({ isLocked }) => Boolean(isLocked)), [false, true, true, true, false]);
      assert.equal(body[1].title, 'Title 2');
      assert.ok(!JSON.stringify(body.slice(1, 4)).includes('Secret'));
    });
  }

  test('are open when virtual machines were chosen', async () => {
    const { body } = await call('listQuestions', { query: { environment: 'vm' } });
    assert.ok(body.every(item => !item.isLocked && item.question.startsWith('Secret task')));
    assert.deepEqual(body.map(({ needs }) => needs), [undefined, 'vm', 'vm', 'vm', undefined]);
  });

  test('keep their solution', async () => {
    const params = { questionId: 'practice-010-2' };
    assert.equal((await call('getSolution', { params })).code, 403);
    assert.deepEqual(await call('getSolution', { params, query: { environment: 'vm' } }), { code: 200, body: { solution: 'Secret solution' } });
  });

  test('cannot be started, and leave no session behind', async () => {
    const { code, body } = await start(2);
    assert.equal(code, 403);
    assert.equal(body.error, 'Locked');
    assert.deepEqual([redis, commands], [{}, []]);
  });

  test('cannot be opened in a running session, which stays as it is', async () => {
    const examId = await startReady(1);
    const before = { ...redis };
    assert.equal((await change(examId, 2)).code, 403);
    assert.deepEqual(redis, before);
    assert.equal(commands.length, 1);
  });
});

describe('starting a question', () => {
  test('uses containers for questions that do not need virtual machines, whatever was chosen', async () => {
    const examId = await startReady(1, 'vm');
    assert.deepEqual(commands, [`prepare-exam-env 2 ${examId} 1`]);
    const other = await change(examId, 5, 'vm');
    assert.equal(other.code, 202);
    assert.equal(commands[1], `prepare-question-env ${examId} 5`);
  });

  test('starts the machines in the state of the question, and never passes on unknown states', async () => {
    const examId = await startReady(2, 'vm');
    assert.deepEqual(commands, [`prepare-exam-env 2 ${examId} 2 ready`]);
    await change(examId, 3, 'vm');
    await until(() => redis[`status ${examId}`] === 'READY');
    await change(examId, 4, 'vm');
    await until(() => redis[`status ${examId}`] === 'READY');
    assert.deepEqual(commands.slice(1), [`prepare-question-env ${examId} 3 upgrade`, `prepare-question-env ${examId} 4 ready`]);
  });

  test('changes the kind of cluster in a running session', async () => {
    const examId = await startReady(1, 'vm');
    await change(examId, 2, 'vm');
    await until(() => redis[`status ${examId}`] === 'READY');
    await change(examId, 1, 'vm');
    await until(() => redis[`status ${examId}`] === 'READY');
    assert.deepEqual(commands.slice(1), [`prepare-exam-env 2 ${examId} 2 ready`, `prepare-exam-env 2 ${examId} 1`]);
  });

  test('tells how long it takes', async () => {
    const warmUp = examId => JSON.parse(redis[`info ${examId}`]).warmUpTimeInSeconds;
    const examId = await startReady(1, 'vm');
    assert.equal(warmUp(examId), 60);
    await change(examId, 2, 'vm');
    await until(() => redis[`status ${examId}`] === 'READY');
    assert.ok(warmUp(examId) <= 60);
    await change(examId, 3, 'vm');
    assert.ok(warmUp(examId) >= 300, 'The first start of a state takes minutes');
  });

  test('accepts only one of two changes at the same time', async () => {
    const examId = await startReady(1, 'vm');
    const results = await Promise.all([change(examId, 2, 'vm'), change(examId, 3, 'vm')]);
    assert.deepEqual(results.map(({ code }) => code).sort(), [202, 409]);
  });
});

describe('a computer that cannot run virtual machines', () => {
  for (const [name, status] of [['without virtualization', NO_KVM], ['without enough memory', NO_MEMORY], ['without the service', null]]) {
    test(`${name} says so, and starts nothing`, async () => {
      machines = status;
      const { code, body } = await start(2, 'vm');
      assert.equal(code, 503);
      assert.ok(body.message.length > 10);
      assert.deepEqual([redis, commands], [{}, []]);
      const { body: shown } = await call('getVirtualMachines');
      assert.equal(shown.available, false);
      assert.equal(shown.message, body.message);
    });

    test(`${name} can still practice with containers`, async () => {
      machines = status;
      await startReady(1);
      assert.equal(commands.length, 1);
    });
  }

  test('may try it when the running cluster is deleted for it, because that frees memory', async () => {
    const examId = await startReady(1, 'vm');
    machines = NO_MEMORY;
    assert.equal((await change(examId, 2, 'vm')).code, 202);
    await until(() => redis[`status ${examId}`] === 'READY');
    machines = NO_KVM;
    assert.equal((await change(examId, 3, 'vm')).code, 503);
  });
});

describe('the steps of a start', () => {
  // Look at them while the command still runs
  async function stepsOf(action) {
    let steps;
    finish = () => { steps = jumphostService.getSetup(redis.current); };
    await action();
    await until(() => steps);
    finish = () => {};
    return steps;
  }

  test('of a saved state are short, and of a new one include making it', async () => {
    output = ['STEP machines'];
    let setup = await stepsOf(() => start(2, 'vm'));
    assert.deepEqual(setup.steps.map(({ name }) => name), ['desktop', 'machines', 'question']);
    assert.equal(setup.current, 1);
    await until(() => redis[`status ${redis.current}`] === 'READY');

    output = ['STEP prepare 2 6'];
    setup = await stepsOf(() => change(redis.current, 3, 'vm'));
    assert.deepEqual(setup.steps.map(({ name }) => name), ['prepare', 'machines', 'question']);
    assert.deepEqual([setup.current, setup.done, setup.total], [0, 2, 6]);
  });

  test('of containers only include the cluster when it is a new one', async () => {
    output = [];
    const first = await stepsOf(() => start(1));
    assert.deepEqual(first.steps.map(({ name }) => name), ['desktop', 'cluster', 'connect', 'clean', 'question']);
    await until(() => redis[`status ${redis.current}`] === 'READY');
    const same = await stepsOf(() => change(redis.current, 5));
    assert.deepEqual(same.steps.map(({ name }) => name), ['connect', 'clean', 'question']);
  });

  test('keep the problem that the machines report', async () => {
    output = ['STEP machines', 'PROBLEM The virtual machines need 4.4 GB of free memory.'];
    const { body } = await start(2, 'vm');
    await until(() => redis[`status ${body.id}`] === 'PREPARATION_FAILED');
    assert.equal(jumphostService.getSetup(body.id).problem, 'The virtual machines need 4.4 GB of free memory.');
  });
});
