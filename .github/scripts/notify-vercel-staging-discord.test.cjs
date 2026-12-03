'use strict';

const test = require('node:test');
const assert = require('node:assert/strict');
const notify = require('./notify-vercel-staging-discord.cjs');

const VALID_WEBHOOK = 'https://discord.com/api/webhooks/123456789012345678/test-token_abc123';

function makeCore() {
  const logs = { info: [], failed: [] };
  return {
    logs,
    info(message) {
      logs.info.push(message);
    },
    setFailed(message) {
      logs.failed.push(message);
    },
  };
}

function makeContext({
  state = 'success',
  ref = 'staging',
  environment = 'Preview',
  creator = 'vercel[bot]',
  environmentUrl = 'https://kitchenflow-staging.vercel.app',
  targetUrl = 'https://vercel.com/team/kitchenflow/abc123',
  description = 'Deployment has completed',
  sha = '9d35f841234567890abcdef1234567890abcdef1',
} = {}) {
  return {
    repo: { owner: 'pengusweng', repo: 'kitchenflow' },
    payload: {
      repository: {
        full_name: 'pengusweng/kitchenflow',
        html_url: 'https://github.com/pengusweng/kitchenflow',
      },
      deployment: {
        ref,
        sha,
        environment,
        creator: { login: creator },
      },
      deployment_status: {
        state,
        environment,
        description,
        environment_url: environmentUrl,
        target_url: targetUrl,
        updated_at: '2026-12-03T12:00:00Z',
        creator: { login: creator },
      },
    },
  };
}

test('sends a green Discord embed when a Vercel staging build succeeds', async () => {
  const core = makeCore();
  const requests = [];
  const fetchImpl = async (url, init) => {
    requests.push({ url, init, body: JSON.parse(init.body) });
    return { ok: true, status: 204 };
  };
  const github = {
    rest: {
      repos: {
        getCommit: async () => ({
          data: {
            commit: { message: 'feat(web): ship staging polish\n\nExtra details', author: { name: 'Jeremy' } },
            author: { login: 'jilyu' },
          },
        }),
      },
    },
  };

  const result = await notify({
    github,
    context: makeContext(),
    core,
    webhookUrl: VALID_WEBHOOK,
    fetchImpl,
  });

  assert.equal(result.sent, true);
  assert.equal(requests.length, 1);
  assert.equal(requests[0].url, VALID_WEBHOOK);
  assert.deepEqual(requests[0].body.allowed_mentions, { parse: [] });
  const [embed] = requests[0].body.embeds;
  assert.equal(embed.title, 'Vercel Staging Build Succeeded');
  assert.equal(embed.color, 0x166b3a);
  assert.equal(embed.url, 'https://kitchenflow-staging.vercel.app');
  assert.ok(embed.fields.some((f) => f.name === 'Preview URL' && f.value === 'https://kitchenflow-staging.vercel.app'));
  assert.ok(embed.fields.some((f) => f.name === 'Message' && f.value === 'feat(web): ship staging polish'));
  assert.ok(embed.fields.some((f) => f.name === 'Author' && f.value === 'jilyu'));
});

test('sends a red Discord embed without preview URL when a Vercel staging build fails', async () => {
  const core = makeCore();
  const requests = [];
  const fetchImpl = async (url, init) => {
    requests.push({ url, body: JSON.parse(init.body) });
    return { ok: true, status: 204 };
  };

  const result = await notify({
    github: null,
    context: makeContext({
      state: 'failure',
      description: 'Build failed @everyone',
    }),
    core,
    webhookUrl: VALID_WEBHOOK,
    fetchImpl,
  });

  assert.equal(result.sent, true);
  const [embed] = requests[0].body.embeds;
  assert.equal(embed.title, 'Vercel Staging Build Failed');
  assert.equal(embed.color, 0xb3261e);
  assert.equal(embed.url, 'https://vercel.com/team/kitchenflow/abc123');
  assert.equal(embed.fields.some((f) => f.name === 'Preview URL'), false);
  assert.equal(embed.description.includes('@everyone'), false);
});

test('supports Vercel custom Staging environment even when ref is a commit SHA', async () => {
  const core = makeCore();
  const requests = [];
  const fetchImpl = async (_url, init) => {
    requests.push(JSON.parse(init.body));
    return { ok: true, status: 204 };
  };

  const result = await notify({
    github: null,
    context: makeContext({
      ref: '9d35f841234567890abcdef1234567890abcdef1',
      environment: 'Staging – web',
    }),
    core,
    webhookUrl: VALID_WEBHOOK,
    fetchImpl,
  });

  assert.equal(result.sent, true);
  assert.equal(requests.length, 1);
});

test('skips pending/in_progress states, non-staging deployments, and non-Vercel deployments', async () => {
  const core = makeCore();
  let calls = 0;
  const fetchImpl = async () => {
    calls += 1;
    return { ok: true, status: 204 };
  };

  assert.equal(
    (await notify({ github: null, context: makeContext({ state: 'pending' }), core, webhookUrl: VALID_WEBHOOK, fetchImpl }))
      .reason,
    'non_terminal_state',
  );
  assert.equal(
    (
      await notify({
        github: null,
        context: makeContext({ ref: 'development', environment: 'Preview' }),
        core,
        webhookUrl: VALID_WEBHOOK,
        fetchImpl,
      })
    ).reason,
    'not_staging',
  );
  assert.equal(
    (
      await notify({
        github: null,
        context: makeContext({
          creator: 'github-actions[bot]',
          environmentUrl: 'https://example.com',
          targetUrl: 'https://example.com/logs',
        }),
        core,
        webhookUrl: VALID_WEBHOOK,
        fetchImpl,
      })
    ).reason,
    'not_vercel',
  );
  assert.equal(calls, 0);
});

test('fails clearly without posting when DISCORD_WEBHOOK_URL secret is missing or malformed', async () => {
  const core = makeCore();
  let calls = 0;
  const fetchImpl = async () => {
    calls += 1;
    return { ok: true, status: 204 };
  };

  const result = await notify({
    github: null,
    context: makeContext(),
    core,
    webhookUrl: '',
    fetchImpl,
  });

  assert.equal(result.sent, false);
  assert.equal(result.reason, 'invalid_webhook');
  assert.equal(core.logs.failed.length, 1);
  assert.equal(calls, 0);
});

test('throws on non-2xx Discord responses without exposing the webhook URL', async () => {
  const core = makeCore();
  const fetchImpl = async () => ({ ok: false, status: 429 });

  await assert.rejects(
    () => notify({ github: null, context: makeContext(), core, webhookUrl: VALID_WEBHOOK, fetchImpl }),
    (err) => {
      assert.match(err.message, /HTTP 429/);
      assert.equal(err.message.includes(VALID_WEBHOOK), false);
      return true;
    },
  );
});
