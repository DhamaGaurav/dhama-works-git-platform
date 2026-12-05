import Svg, { Circle, Path } from 'react-native-svg';

import { NODE_R, TIP_R, type GraphGeometry, layoutGraph } from '../graph/layout';
import type { Commit } from '../data/types';
import type { Theme } from '../theme/useTheme';

type Props = {
  commits: Commit[];
  theme: Theme;
};

// The whole graph is one SVG, drawn behind the row list. Nodes sit on the
// same y as their row, so text and graph always line up.
export function CommitGraph({ commits, theme }: Props) {
  const g: GraphGeometry = layoutGraph(commits);
  const color = (lane: number) => theme.lanes[lane % theme.lanes.length];

  return (
    <Svg width={g.width} height={g.height} style={{ position: 'absolute', left: 0, top: 0 }}>
      {g.paths.map((p, i) => (
        <Path key={`p${i}`} d={p.d} stroke={color(p.lane)} strokeWidth={2} fill="none" />
      ))}
      {commits.map((c, row) => {
        const cx = g.x(c.lane);
        const cy = g.y(row);
        const isTip = row === 0;
        return (
          <Circle
            key={c.sha}
            cx={cx}
            cy={cy}
            r={isTip ? TIP_R : NODE_R}
            fill={color(c.lane)}
            stroke={isTip ? theme.c.ground : undefined}
            strokeWidth={isTip ? 2 : 0}
          />
        );
      })}
    </Svg>
  );
}
