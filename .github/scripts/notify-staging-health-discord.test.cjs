'use strict';

const test = require('node:test');
const assert = require('node:assert/strict');
const notify = require('./notify-staging-health-discord.cjs');

const VALID_WEBHOOK = 'https://discord.com/api/webhooks/123456789012345678/test-token_abc123';

function makeCore() {
  const logs = { info: [], warning: [], failed: [] };
  return {
    logs,
    info(message) {
      logs.info.push(message);
    },
    warning(message) {
      logs.warning.push(message);
    },
    setFailed(message) {
      logs.failed.push(message);
    },
  };
}

function makeContext() {
  return {
    runId: 424242,
    payload: {
      repository: { full_name: 'pengusweng/kitchenflow' },
    },
  };
}

test('pings /api/docs and sends a green Discord embed when staging API is healthy', async () => {
  const core = makeCore();
  const requests = [];
  let tick = 1000;
  const now = () => {
    tick += 125;
    return tick;
  };
  const fetchImpl = async (url, init) => {
    requests.push({ url, init });
    if (init.method === 'GET') {
      return { ok: true, status: 200 };
    }
    return { ok: true, status: 204 };
  };

  const outcome = await notify({
    context: makeContext(),
    core,
    apiUrl: 'https://kitchenflow-staging.accela.moe/',
    webhookUrl: VALID_WEBHOOK,
    fetchImpl,
    now,
  });

  assert.equal(outcome.sent, true);
  assert.equal(outcome.healthy, true);
  assert.equal(requests.length, 2);
  assert.equal(requests[0].url, 'https://kitchenflow-staging.accela.moe/api/docs');
  assert.equal(requests[1].url, VALID_WEBHOOK);

  const body = JSON.parse(requests[1].init.body);
  assert.deepEqual(body.allowed_mentions, { parse: [] });
  assert.equal(body.embeds[0].title, 'Staging API Healthy');
  assert.equal(body.embeds[0].color, 0x166b3a);
  assert.ok(body.embeds[0].fields.some((f) => f.name === 'Status' && f.value === 'HTTP 200'));
  assert.ok(body.embeds[0].fields.some((f) => f.name === 'Latency' && f.value === '125 ms'));
  assert.equal(core.logs.failed.length, 0);
});

test('sends a red Discord embed and marks job failed when staging API returns 503', async () => {
  const core = makeCore();
  const requests = [];
  const fetchImpl = async (url, init) => {
    requests.push({ url, init });
    if (init.method === 'GET') {
      return { ok: false, status: 503 };
    }
    return { ok: true, status: 204 };
  };

  const outcome = await notify({
    context: makeContext(),
    core,
    apiUrl: 'https://kitchenflow-staging.accela.moe',
    webhookUrl: VALID_WEBHOOK,
    fetchImpl,
  });

  assert.equal(outcome.sent, true);
  assert.equal(outcome.healthy, false);
  const body = JSON.parse(requests[1].init.body);
  assert.equal(body.embeds[0].title, 'Staging API Unhealthy');
  assert.equal(body.embeds[0].color, 0xb3261e);
  assert.ok(body.embeds[0].fields.some((f) => f.name === 'Status' && f.value === 'HTTP 503'));
  assert.equal(core.logs.failed.length, 1);
});

test('sends a red Discord embed when staging API fetch throws a network/timeout error', async () => {
  const core = makeCore();
  const requests = [];
  const fetchImpl = async (url, init) => {
    requests.push({ url, init });
    if (init.method === 'GET') {
      throw new Error('The operation was aborted due to timeout');
    }
    return { ok: true, status: 204 };
  };

  const outcome = await notify({
    context: makeContext(),
    core,
    apiUrl: '',
    webhookUrl: VALID_WEBHOOK,
    fetchImpl,
  });

  assert.equal(outcome.sent, true);
  assert.equal(outcome.healthy, false);
  const body = JSON.parse(requests[1].init.body);
  assert.equal(body.embeds[0].title, 'Staging API Unhealthy');
  assert.ok(body.embeds[0].fields.some((f) => f.name === 'Status' && f.value === 'Unreachable'));
  assert.ok(body.embeds[0].fields.some((f) => f.name === 'Error' && f.value.includes('timeout')));
  assert.equal(core.logs.failed.length, 1);
});

test('still pings the API and warns without failing when webhook secret is not set', async () => {
  const core = makeCore();
  let getCalls = 0;
  const fetchImpl = async (_url, init) => {
    if (init.method === 'GET') getCalls += 1;
    return { ok: true, status: 200 };
  };

  const outcome = await notify({
    context: makeContext(),
    core,
    apiUrl: 'https://kitchenflow-staging.accela.moe',
    webhookUrl: '',
    fetchImpl,
  });

  assert.equal(outcome.sent, false);
  assert.equal(outcome.reason, 'missing_webhook');
  assert.equal(outcome.healthy, true);
  assert.equal(getCalls, 1);
  assert.equal(core.logs.warning.length, 1);
  assert.equal(core.logs.failed.length, 0);
});

test('fails clearly when webhook secret is malformed', async () => {
  const core = makeCore();
  const fetchImpl = async () => ({ ok: true, status: 200 });

  const outcome = await notify({
    context: makeContext(),
    core,
    apiUrl: 'https://kitchenflow-staging.accela.moe',
    webhookUrl: 'https://example.com/not-discord',
    fetchImpl,
  });

  assert.equal(outcome.sent, false);
  assert.equal(outcome.reason, 'invalid_webhook');
  assert.equal(core.logs.failed.length, 1);
});
