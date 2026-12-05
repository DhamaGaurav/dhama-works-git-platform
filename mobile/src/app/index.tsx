import { router, useFocusEffect } from 'expo-router';
import { useCallback, useState } from 'react';
import { Pressable, RefreshControl, ScrollView, StyleSheet, Text, View } from 'react-native';
import { SafeAreaView } from 'react-native-safe-area-context';

import { getToken } from '../auth/github';
import { useCards } from '../backend/hooks';
import { RepoCard } from '../components/RepoCard';
import { useTheme } from '../theme/useTheme';
import { radius, space } from '../theme/tokens';

// Repos home: the repos the user tracks, read straight from GitHub on the phone.
export default function ReposHome() {
  const theme = useTheme();
  const { c, lanes } = theme;
  const { cards, refreshing, reload } = useCards();
  const [signedIn, setSignedIn] = useState<boolean | null>(null);

  useFocusEffect(
    useCallback(() => {
      getToken().then((t) => setSignedIn(t !== null));
    }, []),
  );

  const repos = (cards ?? []).flatMap((card) => (card.repo ? [card.repo] : []));
  const totalReview = repos.reduce((sum, r) => sum + r.needsReview, 0);
  const totalPrs = repos.reduce((sum, r) => sum + r.openPrs, 0);

  return (
    <SafeAreaView style={[styles.screen, { backgroundColor: c.ground }]} edges={['top']}>
      <View style={styles.header}>
        <View style={styles.titleCol}>
          <Text style={[styles.title, { color: c.ink }]}>Repos</Text>
          <Text style={[styles.sub, { color: c.muted }]}>{cards ? `${cards.length} tracked` : 'Loading…'}</Text>
        </View>
        <Pressable
          onPress={() => router.push('/add')}
          style={[styles.addBtn, { backgroundColor: c.accent }]}
          accessibilityRole="button"
          accessibilityLabel="Add a repo"
        >
          <Text style={[styles.addText, { color: c.accentInk }]}>Add</Text>
        </Pressable>
      </View>

      {signedIn === false ? (
        <Pressable
          onPress={() => router.push('/login')}
          style={[styles.banner, { backgroundColor: c.card }]}
          accessibilityRole="button"
        >
          <Text style={[styles.bannerText, { color: c.ink }]}>Sign in with GitHub to see private repos</Text>
        </Pressable>
      ) : null}

      <View style={[styles.summary, { backgroundColor: c.card, shadowColor: c.shadow }]}>
        <Summary label="open PRs" value={totalPrs} c={c} />
        <Summary label="need review" value={totalReview} c={c} warn={totalReview > 0} />
      </View>

      {cards && cards.length === 0 ? (
        <View style={styles.empty}>
          <Text style={[styles.emptyText, { color: c.muted }]}>
            No repos yet. Tap Add and paste a GitHub repo, like owner/repo, or an Azure DevOps repo address.
          </Text>
        </View>
      ) : (
        <ScrollView
          contentContainerStyle={styles.list}
          showsVerticalScrollIndicator={false}
          refreshControl={<RefreshControl refreshing={refreshing} onRefresh={reload} tintColor={c.muted} />}
        >
          {(cards ?? []).map((card, i) =>
            card.repo ? (
              <RepoCard
                key={card.id}
                repo={card.repo}
                edge={lanes[i % lanes.length]}
                theme={theme}
                onPress={() => router.push(`/repo/${card.id}`)}
              />
            ) : (
              <Pressable
                key={card.id}
                onPress={() => router.push(`/repo/${card.id}`)}
                style={[styles.errorCard, { backgroundColor: c.card }]}
              >
                <Text style={[styles.errorName, { color: c.ink }]}>{card.name}</Text>
                <Text style={[styles.errorText, { color: c.warn }]}>{card.error}</Text>
              </Pressable>
            ),
          )}
        </ScrollView>
      )}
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
  banner: {
    marginHorizontal: space.xl,
    marginBottom: space.md,
    borderRadius: radius.card,
    padding: space.md,
  },
  bannerText: { fontSize: 13, fontWeight: '700' },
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
  empty: { flex: 1, alignItems: 'center', justifyContent: 'center', padding: space.xl },
  emptyText: { fontSize: 14, textAlign: 'center', lineHeight: 20 },
  errorCard: { borderRadius: radius.card, padding: space.lg, gap: space.xs },
  errorName: { fontSize: 15, fontWeight: '700', fontFamily: 'monospace' },
  errorText: { fontSize: 13, lineHeight: 18 },
});
