// Turns a newest-first commit list into lanes and links for the graph.
// Each lane is a slot that is waiting for a particular commit (its next
// parent). A commit takes the lane that is waiting for it, or a free one.
import type { Commit, Link } from '../data/types';

export type RawCommit = {
  sha: string;
  title: string;
  author: string;
  date: string | null;
  parents: string[];
};

export function buildCommits(
  input: RawCommit[],
  heads: Map<string, string>,
  defaultBranch: string,
  age: (iso: string | null) => string,
): Commit[] {
  const rowOf = new Map(input.map((c, i) => [c.sha, i]));
  const waiting: (string | null)[] = [];
  const labels: string[] = [];
  const out: Commit[] = [];

  const freeSlot = () => {
    const i = waiting.indexOf(null);
    return i === -1 ? waiting.length : i;
  };

  input.forEach((raw, row) => {
    let lane = waiting.indexOf(raw.sha);
    if (lane === -1) {
      lane = freeSlot();
      labels[lane] = heads.get(raw.sha) ?? defaultBranch;
    }
    const branch = heads.get(raw.sha) ?? labels[lane] ?? defaultBranch;
    waiting[lane] = null;

    const links: Link[] = [];
    // Only parents inside this list get a row to draw to.
    const parents = raw.parents.filter((p) => rowOf.has(p));
    parents.forEach((parent, idx) => {
      const already = waiting.indexOf(parent);
      if (already !== -1) {
        links.push({ row: rowOf.get(parent)!, lane: already });
        return;
      }
      // The first parent continues this lane; a merge's other parents open a lane.
      const target = idx === 0 && waiting[lane] === null ? lane : freeSlot();
      waiting[target] = parent;
      labels[target] = branch;
      links.push({ row: rowOf.get(parent)!, lane: target });
    });

    out.push({
      sha: raw.sha.slice(0, 7),
      title: raw.title,
      author: raw.author,
      age: age(raw.date),
      branch,
      lane,
      links,
    });
  });
  return out;
}
