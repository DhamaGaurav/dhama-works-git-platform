// Placeholder data until the backend exists. Shapes match what the graph
// and repo list will need, so the real API can replace these one-for-one.

export type Visibility = 'public' | 'private';

export type Repo = {
  id: string;
  name: string;
  visibility: Visibility;
  pushed: string;
  openPrs: number;
  branches: number;
  needsReview: number;
};

export type Link = { row: number; lane: number };

export type Commit = {
  sha: string;
  title: string;
  author: string;
  age: string;
  branch: string;
  lane: number;
  // Edges to the commits this one continues into, by row index below it.
  links: Link[];
  add: number;
  del: number;
};

export const repos: Repo[] = [
  { id: 'paisafetch', name: 'dhamagaurav/paisafetch', visibility: 'public', pushed: '2 days ago', openPrs: 2, branches: 4, needsReview: 1 },
  { id: 'gloss', name: 'dhamagaurav/gloss', visibility: 'private', pushed: '5 hours ago', openPrs: 1, branches: 2, needsReview: 0 },
  { id: 'dhama-works-git-platform', name: 'dhamagaurav/dhama-works-git-platform', visibility: 'public', pushed: 'today', openPrs: 3, branches: 5, needsReview: 2 },
];

// Newest first. Row 0 is the tip of main.
export const commitsByRepo: Record<string, Commit[]> = {
  paisafetch: [
    { sha: 'a41c9e0', title: 'Merge PR #481: email receipts', author: 'Ravi S.', age: '3h', branch: 'main', lane: 0, links: [{ row: 2, lane: 0 }, { row: 1, lane: 1 }], add: 58, del: 4 },
    { sha: 'b3a90e4', title: 'Validate card totals', author: 'Maya K.', age: '1d', branch: 'checkout-v2', lane: 1, links: [{ row: 3, lane: 1 }], add: 18, del: 3 },
    { sha: 'e02b7ad', title: 'Update README', author: 'Ravi S.', age: '1d', branch: 'main', lane: 0, links: [{ row: 4, lane: 0 }], add: 6, del: 1 },
    { sha: '7f2c1d0', title: 'Round tax per line', author: 'Maya K.', age: '2d', branch: 'checkout-v2', lane: 1, links: [{ row: 5, lane: 1 }], add: 9, del: 2 },
    { sha: 'c0d44f1', title: 'Fix webhook retry', author: 'Sam O.', age: '3d', branch: 'main', lane: 0, links: [{ row: 6, lane: 0 }], add: 12, del: 5 },
    { sha: 'c81e9a2', title: 'Split card fee into its own line', author: 'Maya K.', age: '4d', branch: 'checkout-v2', lane: 1, links: [{ row: 6, lane: 0 }], add: 15, del: 2 },
    { sha: '5d19a3c', title: 'Add receipt template', author: 'Ravi S.', age: '6d', branch: 'main', lane: 0, links: [], add: 40, del: 0 },
  ],
};

export function findRepo(id: string): Repo | undefined {
  return repos.find((r) => r.id === id);
}
