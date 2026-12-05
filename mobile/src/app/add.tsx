import { router } from 'expo-router';
import { useState } from 'react';
import { Pressable, StyleSheet, Text, TextInput, View } from 'react-native';
import { SafeAreaView } from 'react-native-safe-area-context';

import { addRepo, errorText } from '../backend/repos';
import { useTheme } from '../theme/useTheme';
import { radius, space } from '../theme/tokens';

// Add a repo to the list. The repo is checked on GitHub before it is saved.
export default function AddRepo() {
  const { c } = useTheme();
  const [value, setValue] = useState('');
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);

  async function save() {
    setBusy(true);
    setError(null);
    try {
      await addRepo(value);
      router.back();
    } catch (e) {
      setError(errorText(e));
    } finally {
      setBusy(false);
    }
  }

  return (
    <SafeAreaView style={[styles.screen, { backgroundColor: c.ground }]} edges={['top', 'bottom']}>
      <View style={styles.header}>
        <Pressable onPress={() => router.back()} accessibilityRole="button" accessibilityLabel="Cancel">
          <Text style={[styles.cancel, { color: c.muted }]}>Cancel</Text>
        </Pressable>
        <Text style={[styles.title, { color: c.ink }]}>Add a repo</Text>
        <View style={styles.spacer} />
      </View>

      <View style={styles.body}>
        <Text style={[styles.label, { color: c.muted }]}>REPO</Text>
        <TextInput
          value={value}
          onChangeText={setValue}
          placeholder="owner/repo or a github.com link"
          placeholderTextColor={c.faint}
          autoCapitalize="none"
          autoCorrect={false}
          autoFocus
          returnKeyType="go"
          onSubmitEditing={save}
          style={[styles.input, { backgroundColor: c.card, color: c.ink }]}
        />
        {error ? <Text style={[styles.error, { color: c.warn }]}>{error}</Text> : null}

        <Pressable
          onPress={save}
          disabled={busy || value.trim() === ''}
          style={[
            styles.button,
            { backgroundColor: c.accent, opacity: busy || value.trim() === '' ? 0.5 : 1 },
          ]}
          accessibilityRole="button"
        >
          <Text style={[styles.buttonText, { color: c.accentInk }]}>{busy ? 'Checking…' : 'Add repo'}</Text>
        </Pressable>
      </View>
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
  },
  cancel: { fontSize: 16 },
  title: { fontSize: 17, fontWeight: '700' },
  spacer: { width: 52 },
  body: { padding: space.xl, gap: space.md },
  label: { fontSize: 12, fontWeight: '700', letterSpacing: 0.5 },
  input: {
    borderRadius: radius.row,
    paddingHorizontal: space.lg,
    paddingVertical: 14,
    fontSize: 16,
    fontFamily: 'monospace',
  },
  error: { fontSize: 14, lineHeight: 20 },
  button: { borderRadius: radius.pill, paddingVertical: 14, alignItems: 'center', marginTop: space.sm },
  buttonText: { fontSize: 16, fontWeight: '700' },
});
