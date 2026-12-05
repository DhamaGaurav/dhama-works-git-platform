'use strict';
const test = require('node:test');
const assert = require('node:assert/strict');
const { createServer } = require('../server');
const { relativeTime } = require('../github');

const NOW = Date.parse('2026-12-05T12:00:00Z');

// Fake GitHub: answers by path, so no network is used.
function fakeGitHub(routes) {
  return async (url, init) => {
    assert.equal(init.headers.Authorization, 'Bearer test-token', 'token must be sent to GitHub');
    const path = new URL(url).pathname + new URL(url).search;
    const hit = routes[path];
    if (!hit) return new Response('{}', { status: 404 });
    return new Response(JSON.stringify(hit), { status: 200 });
  };
}

async function withServer(server, fn) {
  await new Promise((r) => server.listen(0, '127.0.0.1', r));
  const { port } = server.address();
  try {
    await fn(`http://127.0.0.1:${port}`);
  } finally {
    server.close();
  }
}

test('relativeTime formats like the mock data', () => {
  assert.equal(relativeTime('2026-12-05T11:30:00Z', NOW), 'just now');
  assert.equal(relativeTime('2026-12-05T07:00:00Z', NOW), '5 hours ago');
  assert.equal(relativeTime('2026-12-03T12:00:00Z', NOW), '2 days ago');
  assert.equal(relativeTime('2026-11-05T12:00:00Z', NOW), '1 month ago');
});

test('health reports how many repos are tracked', async () => {
  const server = createServer({ token: 'test-token', repos: ['a/b', 'c/d'], fetchImpl: fakeGitHub({}), now: () => NOW });
  await withServer(server, async (base) => {
    const body = await (await fetch(`${base}/api/health`)).json();
    assert.deepEqual(body, { ok: true, tracked: 2 });
  });
});

test('/api/repos returns the phone summary shape', async () => {
  const routes = {
    '/repos/dhamagaurav/gloss': { full_name: 'dhamagaurav/gloss', private: true, pushed_at: '2026-12-05T07:00:00Z' },
    '/repos/dhamagaurav/gloss/branches?per_page=100': [{ name: 'main' }, { name: 'dev' }],
    '/repos/dhamagaurav/gloss/pulls?state=open&per_page=100': [
      { requested_reviewers: [{ login: 'x' }] },
      { requested_reviewers: [] },
    ],
  };
  const server = createServer({ token: 'test-token', repos: ['dhamagaurav/gloss'], fetchImpl: fakeGitHub(routes), now: () => NOW });
  await withServer(server, async (base) => {
    const res = await fetch(`${base}/api/repos`);
    assert.equal(res.status, 200);
    assert.deepEqual(await res.json(), [
      {
        id: 'dhamagaurav-gloss',
        name: 'dhamagaurav/gloss',
        visibility: 'private',
        pushed: '5 hours ago',
        openPrs: 2,
        branches: 2,
        needsReview: 1,
      },
    ]);
  });
});

test('a repo GitHub cannot find returns 404 with a message', async () => {
  const server = createServer({ token: 'test-token', repos: ['nobody/missing'], fetchImpl: fakeGitHub({}), now: () => NOW });
  await withServer(server, async (base) => {
    const res = await fetch(`${base}/api/repos`);
    assert.equal(res.status, 404);
    const body = await res.json();
    assert.match(body.error, /GitHub returned 404/);
    assert.ok(!JSON.stringify(body).includes('test-token'), 'token must never appear in responses');
  });
});

test('write methods are refused', async () => {
  const server = createServer({ token: 'test-token', repos: [], fetchImpl: fakeGitHub({}), now: () => NOW });
  await withServer(server, async (base) => {
    const res = await fetch(`${base}/api/repos`, { method: 'POST' });
    assert.equal(res.status, 405);
  });
});
