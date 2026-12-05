import * as SecureStore from 'expo-secure-store';

// Azure DevOps personal access tokens, one per organisation or server. Kept in
// the device's secure storage and sent only to that organisation's own address.
const KEY = 'azure_tokens';

type Tokens = Record<string, string>;

async function readAll(): Promise<Tokens> {
  const raw = await SecureStore.getItemAsync(KEY);
  return raw ? (JSON.parse(raw) as Tokens) : {};
}

// baseUrl is the organisation address, e.g. "https://dev.azure.com/org".
export async function getAzureToken(baseUrl: string): Promise<string | null> {
  return (await readAll())[baseUrl] ?? null;
}

export async function saveAzureToken(baseUrl: string, token: string): Promise<void> {
  const all = await readAll();
  all[baseUrl] = token;
  await SecureStore.setItemAsync(KEY, JSON.stringify(all));
}
