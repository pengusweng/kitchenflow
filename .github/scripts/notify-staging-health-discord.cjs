'use strict';

const DEFAULT_API_URL = 'https://kitchenflow-staging.accela.moe';
const DISCORD_WEBHOOK_RE = /^https:\/\/(?:discord|discordapp)\.com\/api\/webhooks\/\d+\/[A-Za-z0-9._-]+$/;

function normalizeBaseUrl(rawUrl) {
  const value = typeof rawUrl === 'string' && rawUrl.trim() ? rawUrl.trim() : DEFAULT_API_URL;
  return value.replace(/\/+$/, '');
}

function sanitizeText(text, maxLength = 200) {
  const clean = String(text ?? '')
    .replace(/\r?\n+/g, ' ')
    .replace(/@(everyone|here)/gi, '@\u200b$1')
    .trim();
  if (clean.length <= maxLength) return clean;
  return `${clean.slice(0, maxLength - 1)}…`;
}

async function pingHealthEndpoint(healthUrl, { fetchImpl = fetch, timeoutMs = 90_000, now = Date.now } = {}) {
  const start = now();
  try {
    const response = await fetchImpl(healthUrl, {
      method: 'GET',
      signal: AbortSignal.timeout(timeoutMs),
    });
    const elapsedMs = Math.max(0, Math.round(now() - start));
    return {
      ok: response.ok,
      status: response.status,
      elapsedMs,
      error: response.ok ? null : `HTTP ${response.status}`,
    };
  } catch (err) {
    const elapsedMs = Math.max(0, Math.round(now() - start));
    return {
      ok: false,
      status: null,
      elapsedMs,
      error: err instanceof Error ? err.message : String(err),
    };
  }
}

function buildDiscordPayload({ healthUrl, result, context }) {
  const repoName = context?.payload?.repository?.full_name || 'pengusweng/kitchenflow';
  const runId = context?.runId || process.env.GITHUB_RUN_ID;
  const runUrl = runId ? `https://github.com/${repoName}/actions/runs/${runId}` : null;

  const fields = [
    { name: 'Endpoint', value: healthUrl, inline: false },
    {
      name: 'Status',
      value: result.status !== null ? `HTTP ${result.status}` : 'Unreachable',
      inline: true,
    },
    { name: 'Latency', value: `${result.elapsedMs} ms`, inline: true },
  ];

  if (result.error) {
    fields.push({ name: 'Error', value: sanitizeText(result.error, 180), inline: false });
  }

  if (runUrl) {
    fields.push({ name: 'Workflow Run', value: `[View run](${runUrl})`, inline: true });
  }

  return {
    username: 'KitchenFlow Monitor',
    allowed_mentions: { parse: [] },
    embeds: [
      {
        title: result.ok ? 'Staging API Healthy' : 'Staging API Unhealthy',
        color: result.ok ? 0x166b3a : 0xb3261e,
        fields,
        footer: { text: repoName },
        timestamp: new Date().toISOString(),
      },
    ],
  };
}

async function notifyStagingHealthDiscord({
  context,
  core,
  apiUrl,
  webhookUrl,
  fetchImpl = fetch,
  timeoutMs = 90_000,
  now = Date.now,
}) {
  const healthUrl = `${normalizeBaseUrl(apiUrl)}/api/docs`;
  const result = await pingHealthEndpoint(healthUrl, { fetchImpl, timeoutMs, now });

  const trimmedWebhook = typeof webhookUrl === 'string' ? webhookUrl.trim() : '';
  if (!trimmedWebhook) {
    core.warning?.(
      'STAGING_HEALTH_DISCORD_WEBHOOK_URL secret is not set; skipping Discord notification.',
    );
    if (!result.ok) {
      core.setFailed(`Staging API health check failed (${result.error}) in ${result.elapsedMs} ms.`);
    } else {
      core.info(`Staging API healthy (HTTP ${result.status}) in ${result.elapsedMs} ms.`);
    }
    return { sent: false, reason: 'missing_webhook', healthy: result.ok, result };
  }

  if (!DISCORD_WEBHOOK_RE.test(trimmedWebhook)) {
    core.setFailed(
      'STAGING_HEALTH_DISCORD_WEBHOOK_URL secret is invalid. Add a valid Discord webhook URL under Repository Settings -> Secrets and variables -> Actions.',
    );
    return { sent: false, reason: 'invalid_webhook', healthy: result.ok, result };
  }

  const body = buildDiscordPayload({ healthUrl, result, context });
  const webhookResponse = await fetchImpl(trimmedWebhook, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify(body),
  });

  if (!webhookResponse.ok) {
    throw new Error(`Discord webhook request failed with HTTP ${webhookResponse.status}.`);
  }

  if (!result.ok) {
    core.setFailed(`Staging API health check failed (${result.error}) in ${result.elapsedMs} ms.`);
  } else {
    core.info(`Staging API healthy (HTTP ${result.status}) in ${result.elapsedMs} ms.`);
  }

  return { sent: true, healthy: result.ok, result, payload: body };
}

module.exports = notifyStagingHealthDiscord;
module.exports.buildDiscordPayload = buildDiscordPayload;
module.exports.pingHealthEndpoint = pingHealthEndpoint;
