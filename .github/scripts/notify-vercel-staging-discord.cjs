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

function isVercelCommitStatus(payload) {
  const ctx = String(payload?.context || '').trim();
  if (/^vercel\b/i.test(ctx)) return true;
  return isVercelUrl(payload?.target_url);
}

function isStagingDeployment(deployment, status) {
  const ref = normalizeRef(deployment?.ref);
  if (ref === 'staging') return true;

  const envName = String(status?.environment || deployment?.environment || '');
  return /\bstaging\b/i.test(envName);
}

async function isStagingCommitStatus(payload, github, context) {
  if (Array.isArray(payload?.branches) && payload.branches.length > 0) {
    return payload.branches.some((branch) => branch?.name === 'staging');
  }

  if (payload?.sha && github?.rest?.repos?.listBranchesForHeadCommit && context?.repo?.owner && context?.repo?.repo) {
    try {
      const { data } = await github.rest.repos.listBranchesForHeadCommit({
        owner: context.repo.owner,
        repo: context.repo.repo,
        commit_sha: payload.sha,
      });
      return Array.isArray(data) && data.some((branch) => branch?.name === 'staging');
    } catch {
      return false;
    }
  }

  return false;
}

function sanitizeText(text, maxLength = 200) {
  const clean = String(text ?? '')
    .replace(/\r?\n+/g, ' ')
    .replace(/@(everyone|here)/gi, '@\u200b$1')
    .trim();
  if (clean.length <= maxLength) return clean;
  return `${clean.slice(0, maxLength - 1)}…`;
}

function buildDiscordPayload({
  state,
  sha,
  ref,
  environment,
  description,
  deployUrl,
  logUrl,
  timestamp,
  repository,
  commitSummary,
}) {
  const style = EMBED_STYLE[state] || EMBED_STYLE.error;
  const repoName = repository?.full_name || 'unknown/repo';
  const repoUrl = repository?.html_url || `https://github.com/${repoName}`;
  const shortSha = sha ? sha.slice(0, 7) : 'unknown';
  const commitUrl = sha ? `${repoUrl}/commit/${sha}` : null;
  const cleanRef = normalizeRef(ref) || 'staging';
  const cleanEnv = environment || 'Staging';

  const fields = [
    { name: 'Branch', value: `\`${cleanRef}\``, inline: true },
    { name: 'Environment', value: sanitizeText(cleanEnv, 80), inline: true },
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

  const cleanDesc = description ? sanitizeText(description, 240) : undefined;

  return {
    username: 'KitchenFlow CI',
    allowed_mentions: { parse: [] },
    embeds: [
      {
        title: style.title,
        ...(cleanDesc ? { description: cleanDesc } : {}),
        ...(deployUrl && state === 'success' ? { url: deployUrl } : logUrl ? { url: logUrl } : {}),
        color: style.color,
        fields,
        footer: { text: repoName },
        timestamp: timestamp || new Date().toISOString(),
      },
    ],
  };
}

function extractCommitSummaryFromStatus(payload) {
  const commit = payload?.commit;
  if (!commit) return null;
  const firstLine = (commit?.commit?.message || '').split(/\r?\n/)[0]?.trim() || '';
  const author = commit?.author?.login || commit?.commit?.author?.name || '';
  if (!firstLine && !author) return null;
  return { message: firstLine, author };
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
  const isDeploymentEvent = Boolean(payload.deployment && payload.deployment_status);
  const isStatusEvent = !isDeploymentEvent && typeof payload.state === 'string' && typeof payload.context === 'string';

  if (!isDeploymentEvent && !isStatusEvent) {
    core.info('Skipping: missing deployment_status or commit status payload.');
    return { sent: false, reason: 'missing_payload' };
  }

  let eventDetails;
  if (isDeploymentEvent) {
    const { deployment, deployment_status: status } = payload;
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
    eventDetails = {
      state: status.state,
      sha: typeof deployment.sha === 'string' ? deployment.sha : '',
      ref: deployment.ref,
      environment: status.environment || deployment.environment || 'Staging',
      description: status.description,
      deployUrl: status.environment_url || null,
      logUrl: status.log_url || status.target_url || null,
      timestamp: status.updated_at || status.created_at,
      commitSummary: null,
    };
  } else {
    if (!TERMINAL_STATES.has(payload.state)) {
      core.info(`Skipping non-terminal commit status state: ${payload.state}`);
      return { sent: false, reason: 'non_terminal_state' };
    }
    if (!isVercelCommitStatus(payload)) {
      core.info(`Skipping: commit status "${payload.context}" is not from Vercel.`);
      return { sent: false, reason: 'not_vercel' };
    }
    if (!(await isStagingCommitStatus(payload, github, context))) {
      core.info('Skipping: commit status is not for the staging branch.');
      return { sent: false, reason: 'not_staging' };
    }
    eventDetails = {
      state: payload.state,
      sha: typeof payload.sha === 'string' ? payload.sha : '',
      ref: 'staging',
      environment: 'Staging',
      description: payload.description,
      deployUrl: null,
      logUrl: payload.target_url || null,
      timestamp: payload.updated_at || payload.created_at,
      commitSummary: extractCommitSummaryFromStatus(payload),
    };
  }

  const trimmedWebhook = typeof webhookUrl === 'string' ? webhookUrl.trim() : '';
  if (!DISCORD_WEBHOOK_RE.test(trimmedWebhook)) {
    const message =
      'DISCORD_WEBHOOK_URL secret is missing or invalid. Add a Discord webhook URL under Repository Settings -> Secrets and variables -> Actions.';
    core.setFailed(message);
    return { sent: false, reason: 'invalid_webhook' };
  }

  const commitSummary =
    eventDetails.commitSummary || (await resolveCommitSummary(github, context, eventDetails.sha));
  const body = buildDiscordPayload({
    ...eventDetails,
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

  core.info(
    `Reported Vercel staging build (${eventDetails.state}) for ${eventDetails.sha.slice(0, 7) || 'unknown'} to Discord.`,
  );
  return { sent: true, state: eventDetails.state, payload: body };
}

module.exports = notifyVercelStagingDiscord;
module.exports.buildDiscordPayload = buildDiscordPayload;
module.exports.isStagingDeployment = isStagingDeployment;
module.exports.isVercelDeployment = isVercelDeployment;
module.exports.isVercelCommitStatus = isVercelCommitStatus;
