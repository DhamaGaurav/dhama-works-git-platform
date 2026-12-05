'use strict';
// Reads repo summaries from the GitHub REST API. Read-only; the token is sent
// only to api.github.com and is never logged or returned to callers.

const API = 'https://api.github.com';

class GitHubError extends Error {
  constructor(status, message) {
    super(message);
    this.status = status;
  }
}

async function ghGet(path, { token, fetchImpl }) {
  const res = await fetchImpl(`${API}${path}`, {
    headers: {
      Accept: 'application/vnd.github+json',
      'X-GitHub-Api-Version': '2022-11-28',
      'User-Agent': 'dhama-works-backend',
      Authorization: `Bearer ${token}`,
    },
  });
  if (!res.ok) {
    throw new GitHubError(res.status, `GitHub returned ${res.status} for ${path.split('?')[0]}`);
  }
  return res.json();
}

// "2024-05-01T10:00:00Z" -> "5 hours ago", "2 days ago", ...
function relativeTime(iso, nowMs) {
  const mins = Math.max(0, Math.floor((nowMs - Date.parse(iso)) / 60000));
  if (mins < 60) return 'just now';
  const hours = Math.floor(mins / 60);
  if (hours < 24) return hours === 1 ? '1 hour ago' : `${hours} hours ago`;
  const days = Math.floor(hours / 24);
  if (days < 30) return days === 1 ? '1 day ago' : `${days} days ago`;
  const months = Math.floor(days / 30);
  return months === 1 ? '1 month ago' : `${months} months ago`;
}

// fullName is "owner/repo". Returns the summary shape the phone app's Repo type uses.
// Note: the first page only (up to 100 branches and 100 open pull requests).
async function loadRepo(fullName, { token, fetchImpl, now }) {
  const [owner, name] = String(fullName).split('/');
  if (!owner || !name) throw new GitHubError(400, `Bad repo "${fullName}", use owner/repo`);
  const base = `/repos/${encodeURIComponent(owner)}/${encodeURIComponent(name)}`;
  const opts = { token, fetchImpl };
  const [repo, branches, pulls] = await Promise.all([
    ghGet(base, opts),
    ghGet(`${base}/branches?per_page=100`, opts),
    ghGet(`${base}/pulls?state=open&per_page=100`, opts),
  ]);
  return {
    id: `${owner}-${name}`.toLowerCase(),
    name: repo.full_name,
    visibility: repo.private ? 'private' : 'public',
    pushed: relativeTime(repo.pushed_at, now()),
    openPrs: pulls.length,
    branches: branches.length,
    // Open pull requests that have at least one reviewer requested and are waiting on them.
    needsReview: pulls.filter((p) => Array.isArray(p.requested_reviewers) && p.requested_reviewers.length > 0).length,
  };
}

module.exports = { loadRepo, relativeTime, GitHubError };
