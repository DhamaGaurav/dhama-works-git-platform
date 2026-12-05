// Tracked repos, kept on the phone in SecureStore (iOS Keychain). The GitHub
// token is kept by src/auth/github.ts under its own key.
import * as SecureStore from 'expo-secure-store';

export type Tracked = {
  id: string;
  // Missing on repos saved before Azure DevOps support: those are GitHub repos.
  provider?: 'github' | 'azure';
  // GitHub: the owner. Azure: the organisation (or server) label, e.g. "org".
  owner: string;
  repo: string;
  defaultBranch: string;
  // Azure only: the organisation address and the project inside it.
  baseUrl?: string;
  project?: string;
};

const LIST_KEY = 'dw_tracked_repos';

export async function listTracked(): Promise<Tracked[]> {
  const raw = await SecureStore.getItemAsync(LIST_KEY);
  return raw ? (JSON.parse(raw) as Tracked[]) : [];
}

export async function saveTracked(list: Tracked[]): Promise<void> {
  await SecureStore.setItemAsync(LIST_KEY, JSON.stringify(list));
}
