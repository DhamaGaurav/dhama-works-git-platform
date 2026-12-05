// Lane geometry, taken from the web graph (index.html):
// - lane x = 17 + spacing * lane
// - a straight vertical line stays in its lane
// - an S-bend (cubic) is drawn only where a link changes lane, with bend
//   height min(26, dy * 0.4)
// - newest commit at the top
import type { Commit } from '../data/types';

export const ROW_H = 56;
export const NODE_R = 4.5;
export const TIP_R = 6;
const BEND_MAX = 26;

export type GraphGeometry = {
  width: number;
  height: number;
  x: (lane: number) => number;
  y: (row: number) => number;
  paths: { d: string; lane: number }[];
};

export function layoutGraph(commits: Commit[], spacing = 20): GraphGeometry {
  const x = (lane: number) => 17 + spacing * lane;
  const y = (row: number) => ROW_H * row + ROW_H / 2;
  const maxLane = commits.reduce((m, c) => Math.max(m, c.lane), 0);

  const paths: { d: string; lane: number }[] = [];
  commits.forEach((c, row) => {
    for (const link of c.links) {
      const x1 = x(c.lane);
      const y1 = y(row);
      const x2 = x(link.lane);
      const y2 = y(link.row);
      if (x1 === x2) {
        paths.push({ d: `M${x1} ${y1} L${x2} ${y2}`, lane: c.lane });
      } else {
        const dy = y2 - y1;
        const bend = Math.min(BEND_MAX, dy * 0.4);
        paths.push({
          d: `M${x1} ${y1} C${x1} ${y1 + bend} ${x2} ${y2 - bend} ${x2} ${y2}`,
          lane: c.lane,
        });
      }
    }
  });

  return {
    width: x(maxLane) + 17,
    height: ROW_H * commits.length,
    x,
    y,
    paths,
  };
}
