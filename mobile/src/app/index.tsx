import { router } from 'expo-router';
import { ScrollView, StyleSheet, Text, View } from 'react-native';
import { SafeAreaView } from 'react-native-safe-area-context';

import { RepoCard } from '../components/RepoCard';
import { repos } from '../data/mock';
import { useTheme } from '../theme/useTheme';
import { space } from '../theme/tokens';

// Repos home: tracked repos only. Adding repos lives behind the Add button,
// so nothing here is a repo the user is not working with.
export default function ReposHome() {
  const theme = useTheme();
  const { c, lanes } = theme;

  const totalReview = repos.reduce((sum, r) => sum + r.needsReview, 0);
  const totalPrs = repos.reduce((sum, r) => sum + r.openPrs, 0);

  return (
    <SafeAreaView style={[styles.screen, { backgroundColor: c.ground }]} edges={['top']}>
      <View style={styles.header}>
        <View style={styles.titleCol}>
          <Text style={[styles.title, { color: c.ink }]}>Repos</Text>
          <Text style={[styles.sub, { color: c.muted }]}>{repos.length} tracked</Text>
        </View>
        <View style={[styles.addBtn, { backgroundColor: c.accent }]}>
          <Text style={[styles.addText, { color: c.accentInk }]}>Add</Text>
        </View>
      </View>

      <View style={[styles.summary, { backgroundColor: c.card, shadowColor: c.shadow }]}>
        <Summary label="open PRs" value={totalPrs} c={c} />
        <Summary label="need review" value={totalReview} c={c} warn={totalReview > 0} />
      </View>

      <ScrollView contentContainerStyle={styles.list} showsVerticalScrollIndicator={false}>
        {repos.map((repo, i) => (
          <RepoCard
            key={repo.id}
            repo={repo}
            edge={lanes[i % lanes.length]}
            theme={theme}
            onPress={() => router.push(`/repo/${repo.id}`)}
          />
        ))}
      </ScrollView>
    </SafeAreaView>
  );
}

function Summary({
  label,
  value,
  c,
  warn,
}: {
  label: string;
  value: number;
  c: ReturnType<typeof useTheme>['c'];
  warn?: boolean;
}) {
  return (
    <View style={styles.sumItem}>
      <Text style={[styles.sumValue, { color: warn ? c.warn : c.ink }]}>{value}</Text>
      <Text style={[styles.sumLabel, { color: c.muted }]}>{label}</Text>
    </View>
  );
}

const styles = StyleSheet.create({
  screen: { flex: 1 },
  header: {
    flexDirection: 'row',
    justifyContent: 'space-between',
    alignItems: 'center',
    paddingHorizontal: space.xl,
    paddingTop: space.lg,
    paddingBottom: space.lg,
  },
  titleCol: { gap: 4 },
  title: { fontSize: 30, fontWeight: '800', letterSpacing: -0.6 },
  sub: { fontSize: 13 },
  addBtn: { borderRadius: 999, paddingHorizontal: 16, paddingVertical: 9 },
  addText: { fontSize: 13, fontWeight: '700' },
  summary: {
    marginHorizontal: space.xl,
    borderRadius: 18,
    padding: space.lg,
    flexDirection: 'row',
    justifyContent: 'space-around',
    shadowOffset: { width: 0, height: 12 },
    shadowOpacity: 0.3,
    shadowRadius: 24,
    elevation: 3,
  },
  sumItem: { alignItems: 'center', gap: 2 },
  sumValue: { fontSize: 22, fontWeight: '800', fontFamily: 'monospace' },
  sumLabel: { fontSize: 11 },
  list: {
    paddingHorizontal: space.xl,
    paddingTop: space.lg,
    paddingBottom: 40,
    gap: space.md,
  },
});
