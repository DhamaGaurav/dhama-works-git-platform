import { Pressable, StyleSheet, Text, View } from 'react-native';

import type { Repo } from '../data/types';
import type { Theme } from '../theme/useTheme';
import { radius, space } from '../theme/tokens';

type Props = {
  repo: Repo;
  edge: string;
  theme: Theme;
  onPress: () => void;
};

// One tracked repo. The coloured top edge is the "kind band" from the
// design: a short bar that will fade at the corners once a gradient is added.
export function RepoCard({ repo, edge, theme, onPress }: Props) {
  const { c } = theme;
  const isPublic = repo.visibility === 'public';
  const cut = repo.name.lastIndexOf('/');
  const owner = repo.name.slice(0, cut);
  const shortName = repo.name.slice(cut + 1);

  return (
    <Pressable
      onPress={onPress}
      style={({ pressed }) => [
        styles.card,
        { backgroundColor: c.card, shadowColor: c.shadow, opacity: pressed ? 0.92 : 1 },
      ]}
      accessibilityRole="button"
      accessibilityLabel={`Open ${repo.name}`}
    >
      <View style={[styles.band, { backgroundColor: edge }]} />
      <View style={styles.header}>
        <View style={styles.titleCol}>
          <Text style={[styles.owner, { color: c.muted }]} numberOfLines={1}>{owner}/</Text>
          <Text style={[styles.name, { color: c.ink }]} numberOfLines={1}>{shortName}</Text>
        </View>
        <View style={[styles.chip, { backgroundColor: isPublic ? c.pubBg : c.privBg }]}>
          <Text style={[styles.chipText, { color: isPublic ? c.pubInk : c.privInk }]}>
            {isPublic ? 'Public' : 'Private'}
          </Text>
        </View>
      </View>

      <View style={styles.stats}>
        <Stat label="open PRs" value={repo.openPrs} c={c} />
        <Stat label="branches" value={repo.branches} c={c} />
        <Stat label="need review" value={repo.needsReview} c={c} warn={repo.needsReview > 0} />
      </View>

      <Text style={[styles.pushed, { color: c.faint }]}>Pushed {repo.pushed}</Text>
    </Pressable>
  );
}

function Stat({
  label,
  value,
  c,
  warn,
}: {
  label: string;
  value: number;
  c: Theme['c'];
  warn?: boolean;
}) {
  return (
    <View style={styles.stat}>
      <Text style={[styles.statValue, { color: warn ? c.warn : c.ink }]}>{value}</Text>
      <Text style={[styles.statLabel, { color: c.muted }]}>{label}</Text>
    </View>
  );
}

const styles = StyleSheet.create({
  card: {
    borderRadius: radius.card,
    padding: space.lg,
    paddingTop: space.lg + 4,
    gap: space.md,
    overflow: 'hidden',
    shadowOffset: { width: 0, height: 12 },
    shadowOpacity: 0.3,
    shadowRadius: 24,
    elevation: 3,
  },
  band: {
    position: 'absolute',
    left: 0,
    right: 0,
    top: 0,
    height: 3,
  },
  header: {
    flexDirection: 'row',
    justifyContent: 'space-between',
    alignItems: 'flex-start',
    gap: space.sm,
  },
  titleCol: { flex: 1, minWidth: 0, gap: 2 },
  owner: { fontSize: 12, fontFamily: 'monospace' },
  name: { fontSize: 17, fontWeight: '800', fontFamily: 'monospace' },
  chip: { borderRadius: radius.pill, paddingHorizontal: 10, paddingVertical: 4 },
  chipText: { fontSize: 11, fontWeight: '700' },
  stats: { flexDirection: 'row', gap: space.lg },
  stat: { gap: 2 },
  statValue: { fontSize: 20, fontWeight: '800', fontFamily: 'monospace' },
  statLabel: { fontSize: 11 },
  pushed: { fontSize: 12 },
});
