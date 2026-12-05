import { router } from 'expo-router';
import { useState } from 'react';
import { Pressable, StyleSheet, Text, TextInput, View } from 'react-native';
import { SafeAreaView } from 'react-native-safe-area-context';

import { addAzureRepo, addRepo, errorText } from '../backend/repos';
import { useTheme } from '../theme/useTheme';
import { radius, space } from '../theme/tokens';

type Provider = 'github' | 'azure';

// Add a repo to the list. The repo is checked on its service before it is saved.
export default function AddRepo() {
  const { c } = useTheme();
  const [provider, setProvider] = useState<Provider>('github');
  const [value, setValue] = useState('');
  const [token, setToken] = useState('');
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const azure = provider === 'azure';

  async function save() {
    setBusy(true);
    setError(null);
    try {
      if (azure) await addAzureRepo(value, token);
      else await addRepo(value);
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
        <View style={[styles.switch, { backgroundColor: c.card }]}>
          {(['github', 'azure'] as const).map((p) => {
            const on = provider === p;
            return (
              <Pressable
                key={p}
                onPress={() => {
                  setProvider(p);
                  setError(null);
                }}
                accessibilityRole="button"
                accessibilityState={{ selected: on }}
                style={[styles.segment, on && { backgroundColor: c.accent }]}
              >
                <Text style={[styles.segmentText, { color: on ? c.accentInk : c.muted }]}>
                  {p === 'github' ? 'GitHub' : 'Azure DevOps'}
                </Text>
              </Pressable>
            );
          })}
        </View>

        <Text style={[styles.label, { color: c.muted }]}>REPO</Text>
        <TextInput
          value={value}
          onChangeText={setValue}
          placeholder={azure ? 'https://dev.azure.com/org/project/_git/repo' : 'owner/repo or a github.com link'}
          placeholderTextColor={c.faint}
          autoCapitalize="none"
          autoCorrect={false}
          autoFocus
          returnKeyType={azure ? 'next' : 'go'}
          onSubmitEditing={azure ? undefined : save}
          style={[styles.input, { backgroundColor: c.card, color: c.ink }]}
        />

        {azure ? (
          <>
            <Text style={[styles.label, { color: c.muted }]}>PERSONAL ACCESS TOKEN</Text>
            <TextInput
              value={token}
              onChangeText={setToken}
              placeholder="Code: Read. Leave blank if one is saved"
              placeholderTextColor={c.faint}
              autoCapitalize="none"
              autoCorrect={false}
              secureTextEntry
              returnKeyType="go"
              onSubmitEditing={save}
              style={[styles.input, { backgroundColor: c.card, color: c.ink }]}
            />
          </>
        ) : null}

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
  switch: { flexDirection: 'row', borderRadius: radius.pill, padding: 4 },
  segment: { flex: 1, borderRadius: radius.pill, paddingVertical: 9, alignItems: 'center' },
  segmentText: { fontSize: 14, fontWeight: '700' },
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
