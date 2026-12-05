// GitHub REST calls, made from the phone. Native fetch has no browser CORS
// limits, and the token is sent only to api.github.com.
import type { Commit, Visibility } from '../data/types';
import { buildCommits, type RawCommit } from './graph';
import { agoPhrase, shortAge } from './time';

const API = 'https://api.github.com';

export class BackendError extends Error {}

type GhRepo = {
  private: boolean;
  pushed_at: string | null;
  default_branch: string;
};
type GhBranch = { name: string; commit: { sha: string } };
type GhPull = { requested_reviewers: unknown[] };
type GhCommit = {
  sha: string;
  commit: { message: string; author: { name: string; date: string } | null };
  author: { login: string } | null;
  parents: { sha: string }[];
};

async function ghResponse(path: string, token: string | null): Promise<Response> {
  let res: Response;
  try {
    res = await fetch(`${API}${path}`, {
      headers: {
        Accept: 'application/vnd.github+json',
        'X-GitHub-Api-Version': '2022-11-28',
        ...(token ? { Authorization: `Bearer ${token}` } : {}),
      },
    });
  } catch {
    throw new BackendError("Couldn't reach GitHub. Check your connection.");
  }
  if (res.status === 401) throw new BackendError('GitHub did not accept the token. Check it and try again.');
  if (res.status === 403) throw new BackendError('GitHub refused the request. The token may lack access, or the rate limit was reached.');
  if (res.status === 404) throw new BackendError("Repo not found, or the token can't see it.");
  if (!res.ok) throw new BackendError(`GitHub returned ${res.status}.`);
  return res;
}

async function gh<T>(path: string, token: string | null): Promise<T> {
  const res = await ghResponse(path, token);
  return (await res.json()) as T;
}

/// Total number of items a list endpoint has, read from the Link header's last page.
/// Asks for one item per page so the count is cheap and never capped at 100.
async function ghCount(path: string, token: string | null): Promise<number> {
  const sep = path.includes('?') ? '&' : '?';
  const res = await ghResponse(`${path}${sep}per_page=1`, token);
  const last = res.headers.get('Link')?.match(/[?&]page=(\d+)>; rel="last"/);
  if (last) return Number(last[1]);
  return ((await res.json()) as unknown[]).length;
}

export type RepoSummary = {
  visibility: Visibility;
  pushed: string;
  defaultBranch: string;
  openPrs: number;
  branches: number;
  needsReview: number;
};

export async function fetchRepoSummary(owner: string, repo: string, token: string | null): Promise<RepoSummary> {
  const base = `/repos/${owner}/${repo}`;
  const [info, branches, openPrs, pulls] = await Promise.all([
    gh<GhRepo>(base, token),
    gh<GhBranch[]>(`${base}/branches?per_page=100`, token),
    ghCount(`${base}/pulls?state=open`, token),
    gh<GhPull[]>(`${base}/pulls?state=open&per_page=100`, token),
  ]);
  return {
    visibility: info.private ? 'private' : 'public',
    pushed: info.pushed_at ? `${agoPhrase(info.pushed_at)}` : 'never',
    defaultBranch: info.default_branch,
    openPrs,
    branches: branches.length,
    // Counted from the first 100 open PRs; a repo with more than 100 may undercount here.
    needsReview: pulls.filter((p) => p.requested_reviewers.length > 0).length,
  };
}

export async function fetchTimeline(owner: string, repo: string, defaultBranch: string, token: string | null): Promise<Commit[]> {
  const base = `/repos/${owner}/${repo}`;
  const [commits, branches] = await Promise.all([
    gh<GhCommit[]>(`${base}/commits?sha=${encodeURIComponent(defaultBranch)}&per_page=60`, token),
    gh<GhBranch[]>(`${base}/branches?per_page=100`, token),
  ]);
  const heads = new Map<string, string>();
  for (const b of branches) heads.set(b.commit.sha, b.name);
  const raw: RawCommit[] = commits.map((c) => ({
    sha: c.sha,
    title: c.commit.message.split('\n')[0] || '(no message)',
    author: c.author?.login ?? c.commit.author?.name ?? 'unknown',
    date: c.commit.author?.date ?? null,
    parents: c.parents.map((p) => p.sha),
  }));
  return buildCommits(raw, heads, defaultBranch, shortAge);
}
