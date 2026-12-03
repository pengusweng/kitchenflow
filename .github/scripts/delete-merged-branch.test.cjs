const { test } = require('node:test');
const assert = require('node:assert/strict');
const deleteMergedBranch = require('./delete-merged-branch.cjs');

function fixture(overrides = {}) {
  const deleted = [];
  const logs = [];
  let openDependents = [];
  let deleteError = null;

  const pr = {
    merged: true,
    base: { ref: 'development', repo: { full_name: 'pengusweng/kitchenflow' } },
    head: { ref: 'feature/new-filter', repo: { full_name: 'pengusweng/kitchenflow' } },
    ...overrides,
  };

  return {
    deleted,
    logs,
    setOpenDependents(list) {
      openDependents = list;
    },
    setDeleteError(err) {
      deleteError = err;
    },
    args: {
      github: {
        rest: {
          pulls: {
            list: async () => ({ data: openDependents }),
          },
          git: {
            deleteRef: async (params) => {
              if (deleteError) throw deleteError;
              deleted.push(params);
            },
          },
        },
      },
      context: {
        repo: { owner: 'pengusweng', repo: 'kitchenflow' },
        payload: { pull_request: pr },
      },
      core: {
        info(msg) {
          logs.push(msg);
        },
      },
    },
  };
}

test('deletes a feature branch merged into development', async () => {
  const f = fixture({
    head: { ref: 'feature/modifiers-url', repo: { full_name: 'pengusweng/kitchenflow' } },
  });
  const result = await deleteMergedBranch(f.args);
  assert.equal(result, true);
  assert.deepEqual(f.deleted, [
    { owner: 'pengusweng', repo: 'kitchenflow', ref: 'heads/feature/modifiers-url' },
  ]);
});

test('never deletes development when merging development into staging', async () => {
  const f = fixture({
    base: { ref: 'staging', repo: { full_name: 'pengusweng/kitchenflow' } },
    head: { ref: 'development', repo: { full_name: 'pengusweng/kitchenflow' } },
  });
  const result = await deleteMergedBranch(f.args);
  assert.equal(result, false);
  assert.deepEqual(f.deleted, []);
});

test('does not delete any branch merged into staging or main', async () => {
  for (const baseRef of ['staging', 'main']) {
    const f = fixture({
      base: { ref: baseRef, repo: { full_name: 'pengusweng/kitchenflow' } },
      head: { ref: 'promotion/dev-to-staging', repo: { full_name: 'pengusweng/kitchenflow' } },
    });
    const result = await deleteMergedBranch(f.args);
    assert.equal(result, false);
    assert.deepEqual(f.deleted, []);
  }
});

test('never deletes protected branches even when targeting development', async () => {
  for (const branch of ['main', 'master', 'staging', 'development', 'dev']) {
    const f = fixture({
      head: { ref: branch, repo: { full_name: 'pengusweng/kitchenflow' } },
    });
    const result = await deleteMergedBranch(f.args);
    assert.equal(result, false);
    assert.deepEqual(f.deleted, []);
  }
});

test('skips deletion when PR was closed without merging', async () => {
  const f = fixture({ merged: false });
  const result = await deleteMergedBranch(f.args);
  assert.equal(result, false);
  assert.deepEqual(f.deleted, []);
});

test('skips deletion for fork PRs', async () => {
  const f = fixture({
    head: { ref: 'feature/fork-change', repo: { full_name: 'contributor/kitchenflow' } },
  });
  const result = await deleteMergedBranch(f.args);
  assert.equal(result, false);
  assert.deepEqual(f.deleted, []);
});

test('keeps branch when another open PR targets it', async () => {
  const f = fixture();
  f.setOpenDependents([{ number: 350 }]);
  const result = await deleteMergedBranch(f.args);
  assert.equal(result, false);
  assert.deepEqual(f.deleted, []);
});

test('treats an already-deleted branch (422 or 404) as a no-op and rethrows other errors', async () => {
  for (const status of [404, 422]) {
    const f = fixture();
    f.setDeleteError(Object.assign(new Error('Reference does not exist'), { status }));
    const result = await deleteMergedBranch(f.args);
    assert.equal(result, false);
  }

  const f = fixture();
  f.setDeleteError(Object.assign(new Error('Forbidden'), { status: 403 }));
  await assert.rejects(deleteMergedBranch(f.args), /Forbidden/);
});
