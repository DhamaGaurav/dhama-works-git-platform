import { router, useLocalSearchParams } from 'expo-router';
import { Alert, Pressable, ScrollView, StyleSheet, Text, View } from 'react-native';
import { SafeAreaView } from 'react-native-safe-area-context';

import { useTimeline } from '../../backend/hooks';
import { removeRepo } from '../../backend/repos';
import { CommitGraph } from '../../components/CommitGraph';
import { ROW_H, layoutGraph } from '../../graph/layout';
import { useTheme } from '../../theme/useTheme';
import { radius, space } from '../../theme/tokens';

// Timeline: one lane graph on the left, commit rows beside it. Newest at top.
export default function Timeline() {
  const { id } = useLocalSearchParams<{ id: string }>();
  const theme = useTheme();
  const { c, lanes } = theme;
  const { status, name, commits, error, reload } = useTimeline(id);

  const geometry = layoutGraph(commits);
  const graphWidth = geometry.width + space.sm;

  function confirmRemove() {
    Alert.alert('Remove this repo?', 'It stays on GitHub; it only leaves this list.', [
      { text: 'Cancel', style: 'cancel' },
      {
        text: 'Remove',
        style: 'destructive',
        onPress: async () => {
          await removeRepo(id);
          router.back();
        },
      },
    ]);
  }

  return (
    <SafeAreaView style={[styles.screen, { backgroundColor: c.ground }]} edges={['top']}>
      <View style={styles.header}>
        <Pressable
          onPress={() => router.back()}
          style={[styles.back, { backgroundColor: c.card, shadowColor: c.shadow }]}
          accessibilityRole="button"
          accessibilityLabel="Back"
        >
          <Text style={[styles.backText, { color: c.ink }]}>‹</Text>
        </Pressable>
        <Text style={[styles.repoName, { color: c.muted }]} numberOfLines={1}>
          {name || 'Loading…'}
        </Text>
        <Pressable onPress={confirmRemove} accessibilityRole="button" accessibilityLabel="Remove repo">
          <Text style={[styles.remove, { color: c.crit }]}>Remove</Text>
        </Pressable>
      </View>

      {status === 'error' ? (
        <View style={styles.empty}>
          <Text style={[styles.emptyText, { color: c.warn }]}>{error}</Text>
          <Pressable onPress={reload} accessibilityRole="button" style={[styles.retry, { backgroundColor: c.accent }]}>
            <Text style={[styles.retryText, { color: c.accentInk }]}>Try again</Text>
          </Pressable>
        </View>
      ) : status === 'loading' && commits.length === 0 ? (
        <View style={styles.empty}>
          <Text style={[styles.emptyText, { color: c.muted }]}>Loading commits…</Text>
        </View>
      ) : commits.length === 0 ? (
        <View style={styles.empty}>
          <Text style={[styles.emptyText, { color: c.muted }]}>No commits to show yet.</Text>
        </View>
      ) : (
        <ScrollView showsVerticalScrollIndicator={false} contentContainerStyle={{ paddingBottom: 120 }}>
          <View style={{ height: geometry.height }}>
            <View style={[styles.graphCol, { width: graphWidth, height: geometry.height }]}>
              <CommitGraph commits={commits} theme={theme} />
            </View>
            {commits.map((commit, row) => {
              const lane = lanes[commit.lane % lanes.length];
              return (
                <View
                  key={`${commit.sha}-${row}`}
                  style={[styles.row, { height: ROW_H, top: row * ROW_H, left: graphWidth, right: 0 }]}
                >
                  <View style={styles.rowText}>
                    <Text style={[styles.title, { color: c.ink }]} numberOfLines={1}>
                      {commit.title}
                    </Text>
                    <Text style={[styles.meta, { color: c.muted }]} numberOfLines={1}>
                      <Text style={styles.mono}>{commit.sha}</Text> · {commit.author} · {commit.age}
                    </Text>
                  </View>
                  <View style={[styles.branchTag, { borderLeftColor: lane }]}>
                    <Text style={[styles.branchText, { color: c.muted }]} numberOfLines={1}>
                      {commit.branch}
                    </Text>
                  </View>
                </View>
              );
            })}
          </View>
        </ScrollView>
      )}
    </SafeAreaView>
  );
}

const styles = StyleSheet.create({
  screen: { flex: 1 },
  header: {
    flexDirection: 'row',
    alignItems: 'center',
    justifyContent: 'space-between',
    paddingHorizontal: space.xl,
    paddingVertical: space.md,
    gap: space.sm,
  },
  back: {
    width: 36,
    height: 36,
    borderRadius: radius.pill,
    alignItems: 'center',
    justifyContent: 'center',
    shadowOffset: { width: 0, height: 4 },
    shadowOpacity: 0.2,
    shadowRadius: 10,
    elevation: 2,
  },
  backText: { fontSize: 24, marginTop: -3 },
  repoName: { flex: 1, textAlign: 'center', fontSize: 12, fontFamily: 'monospace' },
  remove: { fontSize: 13, fontWeight: '700' },
  graphCol: { position: 'absolute', left: 0, top: 0 },
  row: {
    position: 'absolute',
    flexDirection: 'row',
    alignItems: 'center',
    justifyContent: 'space-between',
    paddingRight: space.xl,
    gap: space.sm,
  },
  rowText: { flex: 1, minWidth: 0, gap: 3 },
  title: { fontSize: 14, fontWeight: '700' },
  meta: { fontSize: 12 },
  mono: { fontFamily: 'monospace' },
  branchTag: { borderLeftWidth: 3, paddingLeft: 6, maxWidth: 120 },
  branchText: { fontSize: 11, fontFamily: 'monospace' },
  empty: { flex: 1, alignItems: 'center', justifyContent: 'center', gap: space.md, padding: space.xl },
  emptyText: { fontSize: 14, textAlign: 'center', lineHeight: 20 },
  retry: { borderRadius: radius.pill, paddingHorizontal: 18, paddingVertical: 10 },
  retryText: { fontSize: 14, fontWeight: '700' },
});
