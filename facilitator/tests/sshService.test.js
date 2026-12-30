/**
 * Tests of running commands over SSH. Run them with "npm test", they need no SSH server.
 */

const { test, describe, beforeEach } = require('node:test');
const assert = require('node:assert/strict');
const { EventEmitter } = require('node:events');

// --- A stand-in for the SSH connection ---

let run; // What happens with a command: gets the stream of the connection
let connectError = null;
let ended = 0;

class Client extends EventEmitter {
  connect() {
    setImmediate(() => (connectError ? this.emit('error', connectError) : this.emit('ready')));
  }

  exec(command, callback) {
    const stream = new EventEmitter();
    stream.stderr = new EventEmitter();
    callback(null, stream);
    setImmediate(() => run(stream, this));
  }

  end() {
    ended += 1;
  }
}

function replaceModule(path, exports) {
  const id = require.resolve(path);
  require.cache[id] = { id, filename: id, loaded: true, exports };
}

replaceModule('ssh2', { Client });
replaceModule('../src/utils/logger', { info() {}, warn() {}, error() {}, debug() {}, http() {} });

const { executeCommand } = require('../src/services/sshService');

beforeEach(() => {
  connectError = null;
  ended = 0;
});

describe('executeCommand', () => {
  test('gives the output and the exit code', async () => {
    run = stream => {
      stream.emit('data', Buffer.from('one '));
      stream.emit('data', Buffer.from('two'));
      stream.stderr.emit('data', Buffer.from('a warning'));
      stream.emit('close', 0);
    };
    assert.deepEqual(await executeCommand('true'), { exitCode: 0, stdout: 'one two', stderr: 'a warning' });
    assert.equal(ended, 1);
  });

  test('gives other exit codes as a result, not as an error', async () => {
    run = stream => stream.emit('close', 1);
    assert.equal((await executeCommand('false')).exitCode, 1);
  });

  test('fails when the connection is lost before there is an exit code', async () => {
    run = stream => stream.emit('close');
    await assert.rejects(executeCommand('sleep 10'), /connection was lost/);
    assert.equal(ended, 1);
  });

  test('gives no exit code when a signal ended the command', async () => {
    run = stream => stream.emit('close', null, 'KILL');
    assert.deepEqual(await executeCommand('sleep 10'), { exitCode: null, stdout: '', stderr: '' });
  });

  test('fails when there is no connection', async () => {
    connectError = new Error('Connection refused');
    await assert.rejects(executeCommand('true'), /Connection refused/);
  });
});
