// The app's backend, run on the phone. Screens call these functions; they call
// GitHub directly with the signed-in token. No server is involved.
import { getToken } from '../auth/github';
import type { Commit, Repo } from '../data/types';
import { BackendError, fetchRepoSummary, fetchTimeline } from './github';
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

export async function loadCards(): Promise<CardState[]> {
  const token = await getToken();
  const tracked = await listTracked();
  return Promise.all(
    tracked.map(async (t): Promise<CardState> => {
      const name = `${t.owner}/${t.repo}`;
      try {
        const s = await fetchRepoSummary(t.owner, t.repo, token);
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

export async function addRepo(input: string): Promise<string> {
  const parsed = parseRepoInput(input);
  if (!parsed) throw new BackendError('Enter the repo as owner/repo, or paste its github.com link.');
  const id = `gh-${parsed.owner}-${parsed.repo}`.toLowerCase();
  const list = await listTracked();
  if (list.some((t) => t.id === id)) throw new BackendError('That repo is already tracked.');
  // Checks that the repo exists and can be read before it is saved.
  const token = await getToken();
  const s = await fetchRepoSummary(parsed.owner, parsed.repo, token);
  const next: Tracked = { id, owner: parsed.owner, repo: parsed.repo, defaultBranch: s.defaultBranch };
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
  const token = await getToken();
  const commits = await fetchTimeline(tracked.owner, tracked.repo, tracked.defaultBranch, token);
  return { name: `${tracked.owner}/${tracked.repo}`, commits };
}
