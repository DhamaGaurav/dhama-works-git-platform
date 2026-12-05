// Tracked repos, kept on the phone in SecureStore (iOS Keychain). The GitHub
// token is kept by src/auth/github.ts under its own key.
import * as SecureStore from 'expo-secure-store';

export type Tracked = {
  id: string;
  owner: string;
  repo: string;
  defaultBranch: string;
};

const LIST_KEY = 'dw_tracked_repos';

export async function listTracked(): Promise<Tracked[]> {
  const raw = await SecureStore.getItemAsync(LIST_KEY);
  return raw ? (JSON.parse(raw) as Tracked[]) : [];
}

export async function saveTracked(list: Tracked[]): Promise<void> {
  await SecureStore.setItemAsync(LIST_KEY, JSON.stringify(list));
}
