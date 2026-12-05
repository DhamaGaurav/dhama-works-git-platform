#!/usr/bin/env node
'use strict';
// Read-only JSON API for the Dhama Works phone app.
//
// Run (Node 18+, no installs):
//   GITHUB_TOKEN=<fine-grained token, Contents + Pull requests read-only> \
//   REPOS=owner/repo1,owner/repo2 node server.js
//
// Env:
//   GITHUB_TOKEN  required. Read on the server only; never sent to clients or logged.
//   REPOS         required. Comma-separated owner/repo list to track.
//   HOST          default 127.0.0.1. Use 0.0.0.0 to let the phone on your Wi-Fi reach it.
//   PORT          default 8787.

const http = require('http');
const { loadRepo, GitHubError } = require('./github');

function send(res, status, body) {
  res.writeHead(status, { 'Content-Type': 'application/json', 'Cache-Control': 'no-store' });
  res.end(JSON.stringify(body));
}

function createServer({ token, repos, fetchImpl = fetch, now = () => Date.now() }) {
  const opts = { token, fetchImpl, now };
  return http.createServer(async (req, res) => {
    const url = new URL(req.url, 'http://localhost');
    if (req.method !== 'GET') return send(res, 405, { error: 'Read-only API.' });

    if (url.pathname === '/api/health') {
      return send(res, 200, { ok: true, tracked: repos.length });
    }

    if (url.pathname === '/api/repos') {
      try {
        const list = await Promise.all(repos.map((r) => loadRepo(r, opts)));
        return send(res, 200, list);
      } catch (e) {
        const status = e instanceof GitHubError && e.status === 404 ? 404 : 502;
        return send(res, status, { error: e instanceof GitHubError ? e.message : 'Could not reach GitHub.' });
      }
    }

    return send(res, 404, { error: 'Not found.' });
  });
}

module.exports = { createServer };

if (require.main === module) {
  const token = process.env.GITHUB_TOKEN;
  const repos = (process.env.REPOS || '').split(',').map((s) => s.trim()).filter(Boolean);
  if (!token) {
    console.error('Set GITHUB_TOKEN to a GitHub token with read access.');
    process.exit(1);
  }
  if (!repos.length) {
    console.error('Set REPOS to a comma-separated list such as owner/repo.');
    process.exit(1);
  }
  const host = process.env.HOST || '127.0.0.1';
  const port = Number(process.env.PORT || 8787);
  createServer({ token, repos }).listen(port, host, () => {
    console.log(`Dhama Works API on http://${host}:${port} tracking ${repos.length} repo(s)`);
  });
}
