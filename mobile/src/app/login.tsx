import { router } from 'expo-router';
import { useEffect, useRef, useState } from 'react';
import { Linking, Pressable, StyleSheet, Text, View } from 'react-native';
import { SafeAreaView } from 'react-native-safe-area-context';

import { pollForToken, requestDeviceCode, saveToken, type DeviceCode } from '../auth/github';
import { useTheme } from '../theme/useTheme';
import { radius, space } from '../theme/tokens';

// Sign in with GitHub. The user approves a short code on github.com; the app
// keeps the token in secure storage.
export default function Login() {
  const { c } = useTheme();
  const [code, setCode] = useState<DeviceCode | null>(null);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const cancelled = useRef(false);

  useEffect(() => {
    cancelled.current = false;
    return () => {
      cancelled.current = true;
    };
  }, []);

  async function start() {
    setBusy(true);
    setError(null);
    try {
      const dc = await requestDeviceCode();
      setCode(dc);
      await Linking.openURL(dc.verification_uri).catch(() => undefined);
      const token = await pollForToken(dc, () => cancelled.current);
      await saveToken(token);
      router.replace('/');
    } catch (e) {
      if (!cancelled.current) setError(e instanceof Error ? e.message : 'Sign-in failed.');
    } finally {
      setBusy(false);
    }
  }

  return (
    <SafeAreaView style={[styles.screen, { backgroundColor: c.ground }]} edges={['top', 'bottom']}>
      <View style={styles.body}>
        <Text style={[styles.title, { color: c.ink }]}>Sign in</Text>
        <Text style={[styles.sub, { color: c.muted }]}>
          Connect your GitHub account to see the repos you can access.
        </Text>

        {code ? (
          <View style={[styles.card, { backgroundColor: c.card }]}>
            <Text style={[styles.label, { color: c.muted }]}>Enter this code on GitHub</Text>
            <Text selectable style={[styles.code, { color: c.ink }]}>{code.user_code}</Text>
            <Pressable
              onPress={() => Linking.openURL(code.verification_uri)}
              accessibilityRole="link"
            >
              <Text style={[styles.link, { color: c.accent }]}>Open github.com/login/device</Text>
            </Pressable>
            <Text style={[styles.sub, { color: c.muted }]}>Waiting for you to approve…</Text>
          </View>
        ) : null}

        {error ? <Text style={[styles.error, { color: c.warn }]}>{error}</Text> : null}

        {!code ? (
          <Pressable
            onPress={start}
            disabled={busy}
            style={[styles.button, { backgroundColor: c.accent, opacity: busy ? 0.6 : 1 }]}
            accessibilityRole="button"
          >
            <Text style={[styles.buttonText, { color: c.accentInk }]}>
              {busy ? 'Starting…' : 'Sign in with GitHub'}
            </Text>
          </Pressable>
        ) : null}
      </View>
    </SafeAreaView>
  );
}

const styles = StyleSheet.create({
  screen: { flex: 1 },
  body: { flex: 1, padding: space.xl, gap: space.md, justifyContent: 'center' },
  title: { fontSize: 30, fontWeight: '800', letterSpacing: -0.6 },
  sub: { fontSize: 14, lineHeight: 20 },
  card: { borderRadius: 18, padding: space.lg, gap: space.sm },
  label: { fontSize: 13 },
  code: { fontSize: 28, fontWeight: '800', letterSpacing: 2, fontFamily: 'monospace' },
  link: { fontSize: 14, fontWeight: '700' },
  error: { fontSize: 14 },
  button: { borderRadius: radius.pill, paddingVertical: 14, alignItems: 'center' },
  buttonText: { fontSize: 16, fontWeight: '700' },
});
