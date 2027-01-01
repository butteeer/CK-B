/**
 * Tests of what happens to requests while the database is down. They need no Redis.
 */

const { test, describe, beforeEach } = require('node:test');
const assert = require('node:assert/strict');
const { EventEmitter } = require('node:events');

// --- Stand-in for the Redis client ---

const client = Object.assign(new EventEmitter(), { isReady: false, isOpen: true });
const replaceModule = (file, exports) => {
  const id = require.resolve(file);
  require.cache[id] = { id, filename: id, loaded: true, exports };
};
replaceModule('redis', { createClient: () => client });
replaceModule('../src/utils/logger', { info() {}, warn() {}, error() {}, debug() {}, http() {} });

const redisClient = require('../src/utils/redisClient');
const { requireDatabase } = require('../src/middleware/database');

let findUser;
replaceModule('../src/services/accountService', { getSessionUser: token => findUser(token) });
const { loadUser } = require('../src/middleware/session');

const goDown = () => {
  client.isReady = false;
  client.emit('error', new Error('Socket closed unexpectedly'));
};
const comeBack = () => {
  client.isReady = true;
  client.emit('ready');
};

async function request(middleware = requireDatabase, req = {}) {
  const startedAt = Date.now();
  const result = { status: null, isPassedOn: false };
  const res = {
    status(code) { result.status = code; return this; },
    json(body) { result.body = body; return this; }
  };
  await middleware(req, res, () => { result.isPassedOn = true; });
  return { ...result, ms: Date.now() - startedAt };
}

describe('requests while the database is down', () => {
  beforeEach(comeBack);

  test('a working database costs no time', async () => {
    const { isPassedOn, ms } = await request();
    assert.equal(isPassedOn, true);
    assert.ok(ms < 50, `took ${ms} ms`);
  });

  test('a quick restart goes unnoticed', async () => {
    goDown();
    setTimeout(comeBack, 500);
    const { isPassedOn, status } = await request();
    assert.equal(isPassedOn, true);
    assert.equal(status, null);
  });

  test('a longer outage gives an error that says what is wrong', async () => {
    goDown();
    const { isPassedOn, status, body, ms } = await request();
    assert.equal(isPassedOn, false);
    assert.equal(status, 503);
    assert.match(body.message, /database/);
    assert.ok(ms < 4000, `took ${ms} ms`);
  });

  test('only the first request of an outage waits, also after more failed attempts to connect', async () => {
    goDown();
    await request();
    goDown();
    const { status, ms } = await request();
    assert.equal(status, 503);
    assert.ok(ms < 50, `took ${ms} ms`);
  });

  test('everything works again afterwards, and the next outage starts from zero', async () => {
    goDown();
    await request();
    comeBack();
    assert.equal((await request()).isPassedOn, true);
    goDown();
    setTimeout(comeBack, 500);
    assert.equal((await request()).isPassedOn, true);
  });

  test('work in the background still gets the client, and waits by itself', async () => {
    goDown();
    assert.equal(await redisClient.getClient(), client);
  });

  test('a user is not treated like a visitor when the connection is lost during the look-up', async () => {
    const req = { headers: { cookie: 'ckb_session=abc' } };
    findUser = async () => { throw new Error('Socket closed unexpectedly'); };
    const { isPassedOn, status } = await request(loadUser, req);
    assert.equal(isPassedOn, false);
    assert.equal(status, 503);
  });

  test('visitors and users are passed on', async () => {
    findUser = async token => (token ? { id: '1' } : null);
    const visitor = { headers: {} };
    assert.equal((await request(loadUser, visitor)).isPassedOn, true);
    assert.equal(visitor.user, null);
    const user = { headers: { cookie: 'ckb_session=abc' } };
    assert.equal((await request(loadUser, user)).isPassedOn, true);
    assert.deepEqual(user.user, { id: '1' });
  });
});
