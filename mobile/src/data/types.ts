// Shapes the screens draw. Filled in by the in-app backend (src/backend).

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
};
