/**
 * Tests of the Daily Challenge. Run them with "npm test", they need no Redis.
 */

// Far from UTC on purpose: a day must not depend on the time zone of the server
process.env.TZ = 'America/New_York';

const { test, describe, beforeEach } = require('node:test');
const assert = require('node:assert/strict');

const FIRST_DAY = '2026-12-01';
const DAY_MS = 24 * 60 * 60 * 1000;
const KEY = 'daily:questions';

const addDays = (date, days) => new Date(Date.parse(date) + days * DAY_MS).toISOString().slice(0, 10);
const listDays = (from, count) => Array.from({ length: count }, (_, index) => addDays(from, index));

// --- Stand-ins for Redis, the log and the questions ---

const redis = {
  hashes: {},
  lists: {},
  error: null,
  beforeSetNX: null
};

// Answers later, like the real client, so simultaneous requests really overlap
const command = action => async (...args) => {
  await new Promise(resolve => setImmediate(resolve));
  if (redis.error) throw redis.error;
  return action(...args);
};

const hashOf = key => (redis.hashes[key] = redis.hashes[key] || {});

const commands = {
  hGet: command((key, field) => hashOf(key)[field]),
  hGetAll: command(key => Object.assign(Object.create(null), hashOf(key))),
  hmGet: command((key, fields) => fields.map(field => hashOf(key)[field] ?? null)),
  hSet: command((key, field, value) => {
    Object.assign(hashOf(key), typeof field === 'object' ? field : { [field]: value });
    return 1;
  }),
  hSetNX: command((key, field, value) => {
    if (redis.beforeSetNX) redis.beforeSetNX(key, field);
    if (field in hashOf(key)) return false;
    hashOf(key)[field] = value;
    return true;
  }),
  hDel: command((key, field) => delete hashOf(key)[field]),
  lRange: command(key => [...(redis.lists[key] || [])]),
  rPush: command((key, values) => (redis.lists[key] = redis.lists[key] || []).push(...[values].flat()))
};

const client = {
  ...commands,
  multi() {
    const queue = [];
    const transaction = { exec: () => Promise.all(queue.map(run => run())) };
    Object.entries(commands).forEach(([name, run]) => {
      transaction[name] = (...args) => {
        queue.push(() => run(...args));
        return transaction;
      };
    });
    return transaction;
  }
};

let questions = [];

function replaceModule(path, exports) {
  const id = require.resolve(path);
  require.cache[id] = { id, filename: id, loaded: true, exports };
}

replaceModule('../src/utils/logger', { info() {}, warn() {}, error() {}, debug() {}, http() {} });
replaceModule('../src/utils/redisClient', { getClient: async () => client });
replaceModule('../src/services/questionService', {
  listQuestions: () => questions.map(question => ({ ...question })),
  // Includes a question that only exists in full exams, which must never be picked
  listQuestionIds: () => ['exam-only-1', ...questions.map(question => question.id)],
  findQuestion: id => {
    const summary = questions.find(question => question.id === id);
    return summary && { summary: { ...summary }, solution: 'secret' };
  }
});

const store = require('../src/services/accountStore');

// Loaded again for each test, so nothing it remembers can hide a mistake
function loadService() {
  delete require.cache[require.resolve('../src/services/dailyService')];
  return require('../src/services/dailyService');
}

const createQuestion = number => ({
  id: `cka-001-${number}`,
  title: `Question ${number}`,
  question: `Do the task **${number}**.`,
  topic: 'Networking',
  concepts: ['services'],
  category: number % 2 ? 'CKA' : 'CKS',
  difficulty: 'Easy',
  source: undefined,
  points: 7
});

const createQuestions = count => Array.from({ length: count }, (_, index) => createQuestion(index + 1));
const noon = date => new Date(`${date}T12:00:00.000Z`);

const createCheck = (at, id, score = 7, possible = 7) => ({ at, id, score, possible });

beforeEach(() => {
  redis.hashes = {};
  redis.lists = {};
  redis.error = null;
  redis.beforeSetNX = null;
  questions = createQuestions(40);
});

describe('pickQuestionId', () => {
  const { pickQuestionId } = loadService();
  const createIds = count => Array.from({ length: count }, (_, index) => `lab-${index}`);

  test('gives the same question for the same date', () => {
    const ids = createIds(50);
    listDays(FIRST_DAY, 60).forEach(date => {
      assert.equal(pickQuestionId(date, ids), pickQuestionId(date, [...ids]));
    });
  });

  test('does not depend on the order of the IDs, and leaves the list as it is', () => {
    const ids = createIds(50);
    const reversed = [...ids].reverse();
    const mixed = [...ids.slice(20), ...ids.slice(0, 20)];
    const before = [...mixed];
    listDays(FIRST_DAY, 120).forEach(date => {
      const picked = pickQuestionId(date, ids);
      assert.ok(ids.includes(picked));
      assert.equal(pickQuestionId(date, reversed), picked);
      assert.equal(pickQuestionId(date, mixed), picked);
    });
    assert.deepEqual(mixed, before);
  });

  test('repeats no question until all of them had their turn', () => {
    [2, 3, 7, 31, 150].forEach(count => {
      const ids = createIds(count);
      [0, 1, 2].forEach(cycle => {
        const picked = listDays(addDays(FIRST_DAY, cycle * count), count).map(date => pickQuestionId(date, ids));
        assert.equal(new Set(picked).size, count, `${count} questions, cycle ${cycle + 1}`);
      });
    });
  });

  test('works with a single question', () => {
    listDays(FIRST_DAY, 5).forEach(date => assert.equal(pickQuestionId(date, ['only-1']), 'only-1'));
  });
});

describe('getCompleted', () => {
  const { getCompleted } = loadService();
  const days = [
    { date: '2026-12-01', id: 'a-1' },
    { date: '2026-12-02', id: 'b-1' },
    { date: '2026-12-03', id: 'c-1' }
  ];
  const completed = (...checks) => [...getCompleted(checks, days)];

  test('counts full points on the same day', () => {
    assert.deepEqual(completed(createCheck('2026-12-02T10:00:00.000Z', 'b-1')), ['2026-12-02']);
  });

  test('is empty without checks', () => {
    assert.deepEqual(completed(), []);
  });

  test('does not count partial points', () => {
    assert.deepEqual(completed(
      createCheck('2026-12-02T10:00:00.000Z', 'b-1', 6),
      createCheck('2026-12-02T11:00:00.000Z', 'b-1', 0)
    ), []);
  });

  test('does not count a check without any possible points', () => {
    assert.deepEqual(completed(createCheck('2026-12-02T10:00:00.000Z', 'b-1', 0, 0)), []);
  });

  test('does not count another question, or the right question on another day', () => {
    assert.deepEqual(completed(
      createCheck('2026-12-02T10:00:00.000Z', 'x-1'),
      createCheck('2026-12-02T10:00:00.000Z', 'a-1'),
      createCheck('2026-12-02T10:00:00.000Z', 'c-1')
    ), []);
  });

  test('changes the day at midnight UTC', () => {
    assert.deepEqual(completed(createCheck('2026-12-01T23:59:00.000Z', 'b-1')), []);
    assert.deepEqual(completed(createCheck('2026-12-02T00:00:00.000Z', 'b-1')), ['2026-12-02']);
    assert.deepEqual(completed(createCheck('2026-12-02T00:01:00.000Z', 'b-1')), ['2026-12-02']);
    assert.deepEqual(completed(createCheck('2026-12-02T23:59:59.999Z', 'b-1')), ['2026-12-02']);
    assert.deepEqual(completed(createCheck('2026-12-03T00:00:00.000Z', 'b-1')), []);
    assert.deepEqual(completed(createCheck('2026-12-03T00:01:00.000Z', 'b-1')), []);
  });

  test('gives a day once when it was checked several times', () => {
    assert.deepEqual(completed(
      createCheck('2026-12-02T09:00:00.000Z', 'b-1', 2),
      createCheck('2026-12-02T10:00:00.000Z', 'b-1'),
      createCheck('2026-12-02T11:00:00.000Z', 'b-1'),
      createCheck('2026-12-02T12:00:00.000Z', 'b-1', 3)
    ), ['2026-12-02']);
  });

  test('gives the days oldest first, whatever the order of the checks', () => {
    assert.deepEqual(completed(
      createCheck('2026-12-03T10:00:00.000Z', 'c-1'),
      createCheck('2026-12-01T10:00:00.000Z', 'a-1')
    ), ['2026-12-01', '2026-12-03']);
  });
});

describe('getDaily', () => {
  test('has one challenge on the first day', async () => {
    const daily = await loadService().getDaily(null, new Date('2026-12-01T00:00:00.000Z'));
    const question = questions.find(({ id }) => id === daily.question.id);

    assert.deepEqual(Object.keys(daily).sort(), ['completed', 'days', 'nextAt', 'question', 'today']);
    assert.equal(daily.today, FIRST_DAY);
    assert.equal(new Date(daily.nextAt).toISOString(), '2026-12-02T00:00:00.000Z');
    // The way the browser gets it
    assert.deepEqual(JSON.parse(JSON.stringify(daily.question)), JSON.parse(JSON.stringify(question)));
    const { id, title, category, difficulty } = question;
    assert.deepEqual(daily.days, [{ date: FIRST_DAY, id, title, category, difficulty }]);
    assert.deepEqual({ ...redis.hashes[KEY] }, { [FIRST_DAY]: id });
  });

  test('changes the challenge at midnight UTC', async () => {
    const { getDaily } = loadService();
    const before = await getDaily(null, new Date('2026-12-30T23:59:59.999Z'));
    const after = await getDaily(null, new Date('2026-12-31T00:00:00.000Z'));

    assert.equal(before.today, '2026-12-30');
    assert.equal(new Date(before.nextAt).toISOString(), '2026-12-31T00:00:00.000Z');
    assert.equal(after.today, '2026-12-31');
    assert.equal(new Date(after.nextAt).toISOString(), '2027-01-01T00:00:00.000Z');
    assert.notEqual(after.question.id, before.question.id);
    assert.deepEqual(after.days.slice(0, -1), before.days);
  });

  test('has every day since the first one, also when nobody visited', async () => {
    const daily = await loadService().getDaily(null, noon('2027-01-05'));
    assert.deepEqual(daily.days.map(({ date }) => date), listDays(FIRST_DAY, 36));
    assert.equal(daily.days.at(-1).id, daily.question.id);
    assert.equal(new Set(daily.days.map(({ id }) => id)).size, 36);
  });

  test('uses the current time by default', async () => {
    const before = new Date().toISOString().slice(0, 10);
    const { today } = await loadService().getDaily(null);
    assert.ok([before, new Date().toISOString().slice(0, 10)].includes(today));
  });

  test('keeps the questions of all days when questions are added', async () => {
    const before = await loadService().getDaily(null, noon('2026-12-30'));
    questions = [...createQuestions(90).slice(40), ...questions];
    const after = await loadService().getDaily(null, noon('2026-12-30'));
    const nextDay = await loadService().getDaily(null, noon('2026-12-31'));

    assert.deepEqual(after, before);
    assert.deepEqual(nextDay.days.slice(0, -1), before.days);
  });

  test('leaves out a past day whose question was removed, and keeps what is stored', async () => {
    const before = await loadService().getDaily(null, noon('2026-12-10'));
    const removed = before.days[3];
    questions = questions.filter(({ id }) => id !== removed.id);
    const after = await loadService().getDaily(null, noon('2026-12-10'));

    assert.deepEqual(after.days, before.days.filter(({ date }) => date !== removed.date));
    assert.deepEqual(after.question, before.question);
    assert.equal(redis.hashes[KEY][removed.date], removed.id);
  });

  test('picks a new question when the one of today was removed', async () => {
    const before = await loadService().getDaily(null, noon('2026-12-10'));
    questions = questions.filter(({ id }) => id !== before.question.id);
    const [after, second] = await Promise.all([
      loadService().getDaily(null, noon('2026-12-10')),
      loadService().getDaily(null, noon('2026-12-10'))
    ]);

    assert.ok(questions.some(({ id }) => id === after.question.id));
    assert.equal(after.days.at(-1).date, '2026-12-10');
    assert.equal(after.days.at(-1).id, after.question.id);
    assert.deepEqual(after.days.slice(0, -1), before.days.slice(0, -1));
    assert.equal(redis.hashes[KEY]['2026-12-10'], after.question.id);
    assert.deepEqual(second, after);
    assert.deepEqual(await loadService().getDaily(null, noon('2026-12-10')), after);
  });

  test('gives simultaneous first requests the same challenges', async () => {
    const { getDaily } = loadService();
    const [first, second] = await Promise.all([getDaily(null, noon('2026-12-10')), getDaily(null, noon('2026-12-10'))]);
    assert.deepEqual(second, first);
    assert.deepEqual({ ...redis.hashes[KEY] }, Object.fromEntries(first.days.map(({ date, id }) => [date, id])));
  });

  test('uses what another request stored a moment earlier', async () => {
    // The other request picked from another list, for example during an update of CK-B
    redis.beforeSetNX = (key, date) => {
      if (key === KEY && !(date in hashOf(key))) hashOf(key)[date] = 'cka-001-40';
    };
    const daily = await loadService().getDaily(null, noon('2026-12-03'));
    assert.equal(daily.question.id, 'cka-001-40');
    assert.deepEqual(daily.days.map(({ id }) => id), ['cka-001-40', 'cka-001-40', 'cka-001-40']);
  });

  test('has no completed days without a user', async () => {
    assert.equal((await loadService().getDaily(null, noon('2026-12-03'))).completed, null);
  });

  test('gives the completed days of the user, and nobody else', async () => {
    const { getDaily } = loadService();
    const { days } = await getDaily(null, noon('2026-12-05'));
    await store.addCheck('user-1', createCheck(`${days[4].date}T11:00:00.000Z`, days[4].id));
    await store.addCheck('user-1', createCheck(`${days[1].date}T11:00:00.000Z`, days[1].id));
    await store.addCheck('user-1', createCheck(`${days[2].date}T11:00:00.000Z`, days[2].id, 3));
    // An old challenge that is solved today
    await store.addCheck('user-1', createCheck(`${days[4].date}T11:30:00.000Z`, days[0].id));

    const daily = await getDaily({ id: 'user-1', username: 'one' }, noon('2026-12-05'));
    assert.deepEqual(daily.completed, [days[1].date, days[4].date]);
    assert.deepEqual((await getDaily({ id: 'user-2', username: 'two' }, noon('2026-12-05'))).completed, []);
  });

  test('never picks a question that needs virtual machines', async () => {
    questions = createQuestions(6).map((question, index) => (index < 5 ? { ...question, needs: 'vm' } : question));
    const { question, days } = await loadService().getDaily(null, noon(addDays(FIRST_DAY, 9)));
    assert.equal(question.id, 'cka-001-6');
    assert.deepEqual([...new Set(days.map(({ id }) => id))], ['cka-001-6']);
  });

  test('fails when Redis fails, so the caller can answer with an error', async () => {
    redis.error = new Error('Redis is gone');
    await assert.rejects(async () => loadService().getDaily(null, noon('2026-12-03')), /Redis is gone/);
  });
});
