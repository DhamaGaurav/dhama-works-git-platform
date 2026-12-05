// Azure DevOps REST calls, made from the phone with a personal access token
// (Code: Read). Ported from the desktop page's Azure module (index.html).
import { getAzureToken } from '../auth/azure';
import type { Commit, Visibility } from '../data/types';
import { BackendError, type RepoSummary } from './github';
import { buildCommits, type RawCommit } from './graph';
import { agoPhrase, shortAge } from './time';

const API_VERSION = '6.0';

// A repo's place on Azure: the organisation (or server) address, the project and the repo.
export type AzureRef = { baseUrl: string; project: string; repo: string };

// Accepts the address from the browser, for example
//   https://dev.azure.com/{org}/{project}/_git/{repo}
//   https://{org}.visualstudio.com/{project}/_git/{repo}
//   https://{server}/{collection}/{project}/_git/{repo}   (on-premises)
export function parseAzureUrl(input: string): AzureRef | null {
  let u: URL;
  try {
    u = new URL(input.trim());
  } catch {
    return null;
  }
  if (u.protocol !== 'https:' && u.protocol !== 'http:') return null;
  const parts = u.pathname.split('/').filter(Boolean).map(decodeURIComponent);
  const gi = parts.indexOf('_git');
  if (gi < 1 || !parts[gi + 1]) return null;
  const cloud = /(^|\.)dev\.azure\.com$/i.test(u.hostname);
  let project = parts[gi - 1];
  let baseParts = parts.slice(0, gi - 1);
  // https://dev.azure.com/{org}/_git/{repo}: the project is named like the repo
  if (gi === 1 && cloud) {
    project = parts[gi + 1];
    baseParts = parts.slice(0, gi);
  }
  if (!baseParts.length && cloud) return null; // no organisation
  const baseUrl = u.origin + (baseParts.length ? '/' + baseParts.map(encodeURIComponent).join('/') : '');
  return { baseUrl, project, repo: parts[gi + 1] };
}

// "dev.azure.com/org" -> "org"; other servers keep their host and path.
export function azureOwnerLabel(baseUrl: string): string {
  return baseUrl.replace(/^https?:\/\//i, '').replace(/^dev\.azure\.com\//i, '');
}

const repoApi = (r: AzureRef) =>
  `${r.baseUrl}/${encodeURIComponent(r.project)}/_apis/git/repositories/${encodeURIComponent(r.repo)}`;
const stripHeads = (name: string) => name.replace(/^refs\/heads\//, '');

async function azure(url: string, token: string | null): Promise<Response> {
  const target = `${url}${url.includes('?') ? '&' : '?'}api-version=${API_VERSION}`;
  let res: Response;
  try {
    res = await fetch(target, {
      headers: {
        Accept: 'application/json',
        ...(token ? { Authorization: `Basic ${btoa(`:${token}`)}` } : {}),
      },
    });
  } catch {
    throw new BackendError("Couldn't reach Azure DevOps. Check your connection.");
  }
  // A rejected token often comes back as 203 with a sign-in page, not a 401.
  const isJson = (res.headers.get('content-type') ?? '').toLowerCase().includes('json');
  if (res.status === 401 || res.status === 203 || (res.ok && !isJson)) {
    throw new BackendError('Azure DevOps did not accept the token. Check it is correct, not expired, and has Code: Read.');
  }
  if (res.status === 403) throw new BackendError('Azure DevOps refused the request. The token may lack Code: Read for this repo.');
  if (res.status === 404) throw new BackendError("Repo not found, or the token can't see it. Check the organisation, project and repo name.");
  if (!res.ok) throw new BackendError(`Azure DevOps returned ${res.status}.`);
  return res;
}

type AzRefs = { value?: { name: string; objectId: string }[] };
type AzCommit = {
  commitId: string;
  comment?: string;
  author?: { name?: string; date?: string };
  committer?: { date?: string };
  parents?: string[];
};
type AzPull = { reviewers?: { vote?: number }[] };

// Every branch. Azure pages the branch list with a continuation token header.
async function allBranches(r: AzureRef, token: string | null): Promise<{ name: string; sha: string }[]> {
  const out: { name: string; sha: string }[] = [];
  let continuation: string | null = null;
  for (let guard = 0; guard < 50; guard++) {
    const url = `${repoApi(r)}/refs?filter=heads/&$top=1000${continuation ? `&continuationToken=${encodeURIComponent(continuation)}` : ''}`;
    const res = await azure(url, token);
    const json = (await res.json()) as AzRefs;
    for (const b of json.value ?? []) out.push({ name: stripHeads(b.name), sha: b.objectId });
    continuation = res.headers.get('x-ms-continuationtoken');
    if (!continuation) break;
  }
  return out;
}

async function projectVisibility(r: AzureRef, token: string | null): Promise<Visibility> {
  try {
    const res = await azure(`${r.baseUrl}/_apis/projects/${encodeURIComponent(r.project)}`, token);
    const json = (await res.json()) as { visibility?: string };
    return json.visibility === 'public' ? 'public' : 'private';
  } catch {
    // The token may not be allowed to read project details; Azure repos are private by default.
    return 'private';
  }
}

export async function fetchAzureSummary(r: AzureRef, token: string | null): Promise<RepoSummary> {
  const [info, branches, visibility, activePulls] = await Promise.all([
    azure(repoApi(r), token).then((res) => res.json() as Promise<{ defaultBranch?: string }>),
    allBranches(r, token),
    projectVisibility(r, token),
    allPulls(r, token),
  ]);
  const defaultBranch = stripHeads(info.defaultBranch ?? '') || 'main';
  const latest = await latestDate(r, defaultBranch, token);
  return {
    visibility,
    pushed: latest ? agoPhrase(latest) : 'never',
    defaultBranch,
    openPrs: activePulls.length,
    branches: branches.length,
    // Azure has no "requested reviewers" list. A reviewer with no vote yet (vote 0) is one still to review.
    needsReview: activePulls.filter((p) => (p.reviewers ?? []).some((v) => v.vote === 0)).length,
  };
}

// Every active (open) pull request, 100 at a time.
async function allPulls(r: AzureRef, token: string | null): Promise<AzPull[]> {
  const out: AzPull[] = [];
  for (let skip = 0; ; skip += 100) {
    const res = await azure(`${repoApi(r)}/pullrequests?searchCriteria.status=active&$top=100&$skip=${skip}`, token);
    const list = ((await res.json()) as { value?: AzPull[] }).value ?? [];
    out.push(...list);
    if (list.length < 100) return out;
  }
}

async function latestDate(r: AzureRef, branch: string, token: string | null): Promise<string | null> {
  const res = await azure(
    `${repoApi(r)}/commits?searchCriteria.itemVersion.version=${encodeURIComponent(branch)}&searchCriteria.itemVersion.versionType=branch&searchCriteria.$top=1`,
    token,
  );
  const first = ((await res.json()) as { value?: AzCommit[] }).value?.[0];
  return first ? (first.committer?.date ?? first.author?.date ?? null) : null;
}

// Azure's commit list has no parent ids; only the single-commit call does. Asked
// six at a time, the same way the desktop page does it.
async function parentsOf(r: AzureRef, shas: string[], token: string | null): Promise<Map<string, string[]>> {
  const out = new Map<string, string[]>();
  let next = 0;
  async function worker() {
    while (next < shas.length) {
      const sha = shas[next++];
      const json = (await (await azure(`${repoApi(r)}/commits/${sha}`, token)).json()) as AzCommit;
      out.set(sha, (json.parents ?? []).filter(Boolean));
    }
  }
  await Promise.all(Array.from({ length: Math.min(6, shas.length) }, worker));
  return out;
}

export async function fetchAzureTimeline(r: AzureRef, defaultBranch: string, token: string | null): Promise<Commit[]> {
  const [list, branches] = await Promise.all([
    azure(
      `${repoApi(r)}/commits?searchCriteria.itemVersion.version=${encodeURIComponent(defaultBranch)}&searchCriteria.itemVersion.versionType=branch&searchCriteria.$top=60`,
      token,
    ).then(async (res) => ((await res.json()) as { value?: AzCommit[] }).value ?? []),
    allBranches(r, token),
  ]);
  const parents = await parentsOf(r, list.map((c) => c.commitId), token);
  const heads = new Map<string, string>();
  for (const b of branches) heads.set(b.sha, b.name);
  const raw: RawCommit[] = list.map((c) => {
    const message = c.comment ?? '';
    return {
      sha: c.commitId,
      title: message.split('\n')[0] || '(no message)',
      author: c.author?.name ?? 'unknown',
      date: c.committer?.date ?? c.author?.date ?? null,
      parents: parents.get(c.commitId) ?? [],
    };
  });
  return buildCommits(raw, heads, defaultBranch, shortAge);
}

export async function azureTokenFor(baseUrl: string): Promise<string> {
  const token = await getAzureToken(baseUrl);
  if (!token) throw new BackendError('No Azure DevOps token is saved for this organisation. Remove the repo and add it again with a token.');
  return token;
}
