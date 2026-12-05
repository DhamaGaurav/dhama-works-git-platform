// The app's backend, run on the phone. Screens call these functions; they call
// GitHub directly with the signed-in token. No server is involved.
import { getToken } from '../auth/github';
import { saveAzureToken } from '../auth/azure';
import type { Commit, Repo } from '../data/types';
import { azureOwnerLabel, azureTokenFor, fetchAzureSummary, fetchAzureTimeline, parseAzureUrl, type AzureRef } from './azure';
import { BackendError, fetchRepoSummary, fetchTimeline, type RepoSummary } from './github';
import { listTracked, saveTracked, type Tracked } from './store';

export type CardState = {
  id: string;
  name: string;
  repo?: Repo;
  error?: string;
};

export function errorText(e: unknown): string {
  return e instanceof Error ? e.message : 'Something went wrong.';
}

// Accepts "owner/repo" or a github.com link.
export function parseRepoInput(input: string): { owner: string; repo: string } | null {
  const s = input
    .trim()
    .replace(/^https?:\/\/(www\.)?github\.com\//i, '')
    .replace(/\.git$/i, '')
    .replace(/\/+$/, '');
  const m = s.match(/^([A-Za-z0-9_.-]+)\/([A-Za-z0-9_.-]+)$/);
  return m ? { owner: m[1], repo: m[2] } : null;
}

// "owner/repo" for GitHub; "org/project/repo" for Azure DevOps.
export function displayName(t: Tracked): string {
  return t.provider === 'azure' ? `${t.owner}/${t.project}/${t.repo}` : `${t.owner}/${t.repo}`;
}

function azureRefOf(t: Tracked): AzureRef {
  return { baseUrl: t.baseUrl ?? '', project: t.project ?? '', repo: t.repo };
}

// Summary for one tracked repo, read from whichever service it lives on.
async function summaryFor(t: Tracked): Promise<RepoSummary> {
  if (t.provider === 'azure') {
    return fetchAzureSummary(azureRefOf(t), await azureTokenFor(t.baseUrl ?? ''));
  }
  return fetchRepoSummary(t.owner, t.repo, await getToken());
}

export async function loadCards(): Promise<CardState[]> {
  const tracked = await listTracked();
  return Promise.all(
    tracked.map(async (t): Promise<CardState> => {
      const name = displayName(t);
      try {
        const s = await summaryFor(t);
        return {
          id: t.id,
          name,
          repo: {
            id: t.id,
            name,
            visibility: s.visibility,
            pushed: s.pushed,
            openPrs: s.openPrs,
            branches: s.branches,
            needsReview: s.needsReview,
          },
        };
      } catch (e) {
        return { id: t.id, name, error: errorText(e) };
      }
    }),
  );
}

// Lowercase, dashes for anything else: keeps ids safe in a route.
const slug = (s: string) => s.toLowerCase().replace(/[^a-z0-9]+/g, '-');

export async function addRepo(input: string): Promise<string> {
  const parsed = parseRepoInput(input);
  if (!parsed) throw new BackendError('Enter the repo as owner/repo, or paste its github.com link.');
  const id = `gh-${parsed.owner}-${parsed.repo}`.toLowerCase();
  const list = await listTracked();
  if (list.some((t) => t.id === id)) throw new BackendError('That repo is already tracked.');
  // Checks that the repo exists and can be read before it is saved.
  const token = await getToken();
  const s = await fetchRepoSummary(parsed.owner, parsed.repo, token);
  const next: Tracked = { id, provider: 'github', owner: parsed.owner, repo: parsed.repo, defaultBranch: s.defaultBranch };
  await saveTracked([...list, next]);
  return id;
}

// Adds an Azure DevOps repo. A token typed here is checked first and only saved if it works;
// without one, the token saved for that organisation is used.
export async function addAzureRepo(input: string, typedToken: string): Promise<string> {
  const ref = parseAzureUrl(input);
  if (!ref) throw new BackendError('Paste the repo address from Azure DevOps, like https://dev.azure.com/org/project/_git/repo.');
  const pat = typedToken.trim();
  const owner = azureOwnerLabel(ref.baseUrl);
  const id = `az-${slug(owner)}-${slug(ref.project)}-${slug(ref.repo)}`;
  const list = await listTracked();
  if (list.some((t) => t.id === id)) throw new BackendError('That repo is already tracked.');
  const token = pat || (await azureTokenFor(ref.baseUrl));
  const s = await fetchAzureSummary(ref, token);
  if (pat) await saveAzureToken(ref.baseUrl, pat);
  const next: Tracked = {
    id,
    provider: 'azure',
    owner,
    repo: ref.repo,
    project: ref.project,
    baseUrl: ref.baseUrl,
    defaultBranch: s.defaultBranch,
  };
  await saveTracked([...list, next]);
  return id;
}

export async function removeRepo(id: string): Promise<void> {
  const list = await listTracked();
  await saveTracked(list.filter((t) => t.id !== id));
}

export async function loadTimeline(id: string): Promise<{ name: string; commits: Commit[] }> {
  const tracked = (await listTracked()).find((t) => t.id === id);
  if (!tracked) throw new BackendError('This repo is no longer tracked.');
  const commits =
    tracked.provider === 'azure'
      ? await fetchAzureTimeline(azureRefOf(tracked), tracked.defaultBranch, await azureTokenFor(tracked.baseUrl ?? ''))
      : await fetchTimeline(tracked.owner, tracked.repo, tracked.defaultBranch, await getToken());
  return { name: displayName(tracked), commits };
}
