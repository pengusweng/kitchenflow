const ALLOWED_BASE = 'development';
const PROTECTED_BRANCHES = new Set([
  'main',
  'master',
  'staging',
  'development',
  'dev',
  'production',
  'prod',
]);

module.exports = async function deleteMergedBranch({ github, context, core }) {
  const pr = context.payload?.pull_request;
  if (!pr || !pr.merged) {
    core.info('Pull request was not merged; skipping branch deletion.');
    return false;
  }

  const baseBranch = pr.base?.ref;
  if (baseBranch !== ALLOWED_BASE) {
    core.info(
      `Base branch is "${baseBranch ?? ''}" (only PRs merged into "${ALLOWED_BASE}" delete their head branch); skipping.`,
    );
    return false;
  }

  const headRepo = pr.head?.repo?.full_name;
  const baseRepo = pr.base?.repo?.full_name;
  if (!headRepo || headRepo !== baseRepo) {
    core.info('Pull request is from a fork; skipping branch deletion.');
    return false;
  }

  const headBranch = pr.head?.ref;
  if (!headBranch || PROTECTED_BRANCHES.has(headBranch)) {
    core.info(`Branch "${headBranch ?? ''}" is protected; skipping deletion.`);
    return false;
  }

  // Keep the branch if another open PR is stacked on top of it.
  const { data: dependentPrs } = await github.rest.pulls.list({
    ...context.repo,
    state: 'open',
    base: headBranch,
    per_page: 1,
  });
  if (dependentPrs.length > 0) {
    core.info(
      `Branch "${headBranch}" is still targeted by open PR #${dependentPrs[0].number}; skipping deletion.`,
    );
    return false;
  }

  try {
    await github.rest.git.deleteRef({
      ...context.repo,
      ref: `heads/${headBranch}`,
    });
    core.info(`Deleted merged branch "${headBranch}".`);
    return true;
  } catch (error) {
    if (error.status === 404 || error.status === 422) {
      core.info(`Branch "${headBranch}" was already deleted.`);
      return false;
    }
    throw error;
  }
};
