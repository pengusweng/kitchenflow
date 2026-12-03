'use strict';

const TERMINAL_STATES = new Set(['success', 'failure', 'error']);
const DISCORD_WEBHOOK_RE = /^https:\/\/(?:discord|discordapp)\.com\/api\/webhooks\/\d+\/[A-Za-z0-9._-]+$/;
const VERCEL_HOST_RE = /(?:^|\.)vercel\.(?:com|app)$/i;

const EMBED_STYLE = {
  success: { title: 'Vercel Staging Build Succeeded', color: 0x166b3a },
  failure: { title: 'Vercel Staging Build Failed', color: 0xb3261e },
  error: { title: 'Vercel Staging Build Errored', color: 0xb3261e },
};

function normalizeRef(ref) {
  if (typeof ref !== 'string') return '';
  return ref.replace(/^refs\/heads\//, '').trim();
}

function isVercelUrl(value) {
  if (typeof value !== 'string' || !value) return false;
  try {
    const parsed = new URL(value);
    return parsed.protocol === 'https:' && VERCEL_HOST_RE.test(parsed.hostname);
  } catch {
    return false;
  }
}

function isVercelDeployment(deployment, status) {
  const creators = [status?.creator?.login, deployment?.creator?.login]
    .filter((value) => typeof value === 'string')
    .map((value) => value.toLowerCase());

  if (creators.some((login) => login === 'vercel[bot]' || login === 'vercel')) {
    return true;
  }

  return [status?.target_url, status?.log_url, status?.environment_url].some(isVercelUrl);
}

function isStagingDeployment(deployment, status) {
  const ref = normalizeRef(deployment?.ref);
  if (ref === 'staging') return true;

  const envName = String(status?.environment || deployment?.environment || '');
  return /\bstaging\b/i.test(envName);
}

function sanitizeText(text, maxLength = 200) {
  const clean = String(text ?? '')
    .replace(/\r?\n+/g, ' ')
    .replace(/@(everyone|here)/gi, '@\u200b$1')
    .trim();
  if (clean.length <= maxLength) return clean;
  return `${clean.slice(0, maxLength - 1)}…`;
}

function buildDiscordPayload({ deployment, status, repository, commitSummary }) {
  const state = status.state;
  const style = EMBED_STYLE[state] || EMBED_STYLE.error;
  const repoName = repository?.full_name || 'unknown/repo';
  const repoUrl = repository?.html_url || `https://github.com/${repoName}`;
  const sha = typeof deployment?.sha === 'string' ? deployment.sha : '';
  const shortSha = sha ? sha.slice(0, 7) : 'unknown';
  const commitUrl = sha ? `${repoUrl}/commit/${sha}` : null;
  const ref = normalizeRef(deployment?.ref) || 'staging';
  const environment = status?.environment || deployment?.environment || 'Staging';
  const deployUrl = status?.environment_url || null;
  const logUrl = status?.log_url || status?.target_url || null;

  const fields = [
    { name: 'Branch', value: `\`${ref}\``, inline: true },
    { name: 'Environment', value: sanitizeText(environment, 80), inline: true },
    {
      name: 'Commit',
      value: commitUrl ? `[\`${shortSha}\`](${commitUrl})` : `\`${shortSha}\``,
      inline: true,
    },
  ];

  if (commitSummary?.message) {
    fields.push({
      name: 'Message',
      value: sanitizeText(commitSummary.message, 180),
      inline: false,
    });
  }

  if (commitSummary?.author) {
    fields.push({
      name: 'Author',
      value: sanitizeText(commitSummary.author, 80),
      inline: true,
    });
  }

  if (deployUrl && state === 'success') {
    fields.push({ name: 'Preview URL', value: deployUrl, inline: false });
  }

  if (logUrl) {
    fields.push({ name: 'Build Details', value: `[Inspect on Vercel](${logUrl})`, inline: true });
  }

  const description = status?.description ? sanitizeText(status.description, 240) : undefined;

  return {
    username: 'KitchenFlow CI',
    allowed_mentions: { parse: [] },
    embeds: [
      {
        title: style.title,
        ...(description ? { description } : {}),
        ...(deployUrl && state === 'success' ? { url: deployUrl } : logUrl ? { url: logUrl } : {}),
        color: style.color,
        fields,
        footer: { text: repoName },
        timestamp: status?.updated_at || status?.created_at || new Date().toISOString(),
      },
    ],
  };
}

async function resolveCommitSummary(github, context, sha) {
  if (!sha || !github?.rest?.repos?.getCommit || !context?.repo?.owner || !context?.repo?.repo) {
    return null;
  }

  try {
    const { data } = await github.rest.repos.getCommit({
      owner: context.repo.owner,
      repo: context.repo.repo,
      ref: sha,
    });
    const firstLine = (data?.commit?.message || '').split(/\r?\n/)[0]?.trim() || '';
    const author = data?.author?.login || data?.commit?.author?.name || '';
    return { message: firstLine, author };
  } catch {
    return null;
  }
}

async function notifyVercelStagingDiscord({ github, context, core, webhookUrl, fetchImpl = fetch }) {
  const payload = context?.payload || {};
  const deployment = payload.deployment;
  const status = payload.deployment_status;

  if (!deployment || !status) {
    core.info('Skipping: missing deployment or deployment_status payload.');
    return { sent: false, reason: 'missing_payload' };
  }

  if (!TERMINAL_STATES.has(status.state)) {
    core.info(`Skipping non-terminal deployment state: ${status.state}`);
    return { sent: false, reason: 'non_terminal_state' };
  }

  if (!isVercelDeployment(deployment, status)) {
    core.info('Skipping: deployment was not created by Vercel.');
    return { sent: false, reason: 'not_vercel' };
  }

  if (!isStagingDeployment(deployment, status)) {
    core.info(`Skipping: deployment ref "${deployment.ref}" / environment "${deployment.environment}" is not staging.`);
    return { sent: false, reason: 'not_staging' };
  }

  const trimmedWebhook = typeof webhookUrl === 'string' ? webhookUrl.trim() : '';
  if (!DISCORD_WEBHOOK_RE.test(trimmedWebhook)) {
    const message =
      'DISCORD_WEBHOOK_URL secret is missing or invalid. Add a Discord webhook URL under Repository Settings -> Secrets and variables -> Actions.';
    core.setFailed(message);
    return { sent: false, reason: 'invalid_webhook' };
  }

  const commitSummary = await resolveCommitSummary(github, context, deployment.sha);
  const body = buildDiscordPayload({
    deployment,
    status,
    repository: payload.repository,
    commitSummary,
  });

  const response = await fetchImpl(trimmedWebhook, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify(body),
  });

  if (!response.ok) {
    throw new Error(`Discord webhook request failed with HTTP ${response.status}.`);
  }

  core.info(`Reported Vercel staging build (${status.state}) for ${deployment.sha?.slice(0, 7) || 'unknown'} to Discord.`);
  return { sent: true, state: status.state, payload: body };
}

module.exports = notifyVercelStagingDiscord;
module.exports.buildDiscordPayload = buildDiscordPayload;
module.exports.isStagingDeployment = isStagingDeployment;
module.exports.isVercelDeployment = isVercelDeployment;
