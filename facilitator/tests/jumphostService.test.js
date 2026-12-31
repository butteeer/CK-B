/**
 * Tests of preparing and cleaning the exam environment. Run them with "npm test",
 * they need no jumphost and no Redis.
 */

const { test, describe, beforeEach } = require('node:test');
const assert = require('node:assert/strict');

// --- Stand-ins for the other machines, Redis and the log ---

let ssh = {};
let status = null;
let onDesktopReset = () => {};
let onCommand = () => {};
let calls = [];

function replaceModule(path, exports) {
  const id = require.resolve(path);
  require.cache[id] = { id, filename: id, loaded: true, exports };
}

replaceModule('../src/utils/logger', { info() {}, warn() {}, error() {}, debug() {}, http() {} });
replaceModule('../src/utils/redisClient', {
  getExamStatus: async () => status,
  persistExamStatus: async (examId, newStatus) => {
    status = newStatus;
    calls.push(`status ${examId} ${newStatus}`);
  }
});
replaceModule('../src/services/metricService', { sendMetrics: async () => {} });
replaceModule('../src/services/remoteDesktopService', {
  restartVncSession: async () => {
    calls.push('restart desktop');
    onDesktopReset();
  }
});
replaceModule('../src/services/sshService', {
  executeCommand: async (command, target, onOutput) => {
    calls.push(target ? `terminal: ${command}` : `jumphost: ${command}`);
    const answer = target ? { exitCode: 0, stdout: '', stderr: '' } : ssh;
    if (!target) onCommand(onOutput);
    if (answer instanceof Error) throw answer;
    return answer;
  }
});

const jumphostService = require('../src/services/jumphostService');

const SUCCESS = { exitCode: 0, stdout: 'Done', stderr: '' };
const FAILURE = { exitCode: 1, stdout: '', stderr: 'It broke' };

beforeEach(() => {
  ssh = SUCCESS;
  status = null;
  onDesktopReset = () => {};
  onCommand = () => {};
  calls = [];
});

describe('setupExamEnvironment', () => {
  test('prepares the cluster and then sets the status to READY', async () => {
    const result = await jumphostService.setupExamEnvironment('exam-1', 2);
    assert.deepEqual(calls, [
      'status exam-1 PREPARING',
      'restart desktop',
      'jumphost: prepare-exam-env 2 exam-1',
      'status exam-1 READY'
    ]);
    assert.deepEqual(result, {
      success: true,
      message: 'Exam environment prepared successfully',
      details: { stdout: 'Done' }
    });
  });

  test('prepares only one question for practice', async () => {
    await jumphostService.setupExamEnvironment('exam-1', 2, '5');
    assert.ok(calls.includes('jumphost: prepare-exam-env 2 exam-1 5'));
  });

  test('sets the status to PREPARATION_FAILED when the command fails', async () => {
    ssh = FAILURE;
    const result = await jumphostService.setupExamEnvironment('exam-1');
    assert.ok(calls.includes('jumphost: prepare-exam-env 1 exam-1'));
    assert.equal(calls.at(-1), 'status exam-1 PREPARATION_FAILED');
    assert.deepEqual(result, {
      success: false,
      error: 'Failed to prepare exam environment',
      details: { stdout: '', stderr: 'It broke', exitCode: 1 }
    });
  });

  test('sets the status to PREPARATION_FAILED when the jumphost cannot be reached', async () => {
    ssh = new Error('Connection refused');
    const result = await jumphostService.setupExamEnvironment('exam-1');
    assert.equal(calls.at(-1), 'status exam-1 PREPARATION_FAILED');
    assert.deepEqual(result, {
      success: false,
      error: 'Error preparing exam environment',
      message: 'Connection refused'
    });
  });

  ['CLEANING_UP', null].forEach(newStatus => {
    test(`leaves the cluster alone when the session ends first (status ${newStatus})`, async () => {
      onDesktopReset = () => { status = newStatus; };
      const result = await jumphostService.setupExamEnvironment('exam-1');
      assert.equal(result.success, false);
      assert.deepEqual(calls, ['status exam-1 PREPARING', 'restart desktop']);
    });
  });
});

describe('cleanupExamEnvironment', () => {
  test('cleans the cluster, the desktop and the terminal, and then sets the status to COMPLETED', async () => {
    const result = await jumphostService.cleanupExamEnvironment('exam-1');
    assert.equal(calls[0], 'status exam-1 CLEANING_UP');
    assert.deepEqual(calls.slice(1, -1).sort(), [
      'jumphost: cleanup-exam-env',
      'restart desktop',
      'terminal: /usr/local/bin/reset-terminal'
    ]);
    assert.equal(calls.at(-1), 'status exam-1 COMPLETED');
    assert.deepEqual(result, {
      success: true,
      message: 'Exam environment cleaned up successfully',
      details: { stdout: 'Done' }
    });
  });

  test('also succeeds when the desktop cannot be reset', async () => {
    onDesktopReset = () => { throw new Error('Failed to restart VNC session'); };
    const result = await jumphostService.cleanupExamEnvironment('exam-1');
    assert.equal(result.success, true);
    assert.equal(calls.at(-1), 'status exam-1 COMPLETED');
  });

  test('sets the status to CLEANUP_FAILED when the command fails', async () => {
    ssh = FAILURE;
    const result = await jumphostService.cleanupExamEnvironment('exam-1');
    assert.equal(calls.at(-1), 'status exam-1 CLEANUP_FAILED');
    assert.deepEqual(result, {
      success: false,
      error: 'Failed to clean up exam environment',
      details: { stdout: '', stderr: 'It broke', exitCode: 1 }
    });
  });
});

describe('getSetup', () => {
  const names = setup => setup.steps.map(step => step.name);

  test('follows the steps of the script, also when a line comes in parts', async () => {
    const seen = [];
    const look = () => seen.push(jumphostService.getSetup('exam-2'));
    onDesktopReset = look;
    onCommand = send => {
      send('STEP clus'); look();
      send('ter\nSTEP connect\n'); look();
      send('STEP question 1 20\n'); look();
    };
    await jumphostService.setupExamEnvironment('exam-2');
    assert.deepEqual(names(seen[0]), ['desktop', 'cluster', 'connect', 'question']);
    assert.deepEqual(seen.map(setup => setup.current), [0, 0, 2, 3]);
    assert.deepEqual([seen[3].done, seen[3].total], [1, 20]);
    assert.equal(seen[0].steps[1].seconds, undefined);
    assert.equal(seen[2].steps[1].seconds, 0);
    assert.equal(jumphostService.getSetup('exam-2'), undefined, 'gone when it is ready');
  });

  test('ignores other output and unknown steps', async () => {
    let seen;
    onCommand = send => { send('Done\nSTEP unknown\nSTEP clean now\n'); seen = jumphostService.getSetup('exam-3'); };
    await jumphostService.prepareQuestion('exam-3', '5');
    assert.deepEqual(names(seen), ['connect', 'clean', 'question']);
    assert.equal(seen.current, 0);
  });

  test('keeps the step that failed until the session is cleaned up', async () => {
    ssh = FAILURE;
    onCommand = send => send('STEP cluster\n');
    await jumphostService.setupExamEnvironment('exam-4', 2, '5');
    const setup = jumphostService.getSetup('exam-4');
    assert.equal(names(setup)[setup.current], 'cluster');
    ssh = SUCCESS;
    await jumphostService.cleanupExamEnvironment('exam-4');
    assert.equal(jumphostService.getSetup('exam-4'), undefined);
  });
});
