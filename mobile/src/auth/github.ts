import * as SecureStore from 'expo-secure-store';

// OAuth App client ID. It is public (not a secret), so it can live in the app.
export const GITHUB_CLIENT_ID =
  process.env.EXPO_PUBLIC_GITHUB_CLIENT_ID ?? 'Ov23li9tZU8zHrJeX1YC';

// "repo" is needed to read private repos with an OAuth App. It is broad, so the
// token is kept in the device's secure storage and never sent anywhere but GitHub
// and the Dhama Works backend.
const SCOPE = 'repo';
const TOKEN_KEY = 'github_token';

export type DeviceCode = {
  device_code: string;
  user_code: string;
  verification_uri: string;
  expires_in: number;
  interval: number;
};

function form(params: Record<string, string>): string {
  return Object.entries(params)
    .map(([k, v]) => `${encodeURIComponent(k)}=${encodeURIComponent(v)}`)
    .join('&');
}

async function postForm<T>(url: string, body: Record<string, string>): Promise<T> {
  const res = await fetch(url, {
    method: 'POST',
    headers: {
      Accept: 'application/json',
      'Content-Type': 'application/x-www-form-urlencoded',
    },
    body: form(body),
  });
  if (!res.ok) throw new Error(`GitHub returned ${res.status} during sign-in.`);
  return (await res.json()) as T;
}

// Step 1: ask GitHub for a short code the user types on github.com/login/device.
export function requestDeviceCode(): Promise<DeviceCode> {
  return postForm<DeviceCode>('https://github.com/login/device/code', {
    client_id: GITHUB_CLIENT_ID,
    scope: SCOPE,
  });
}

type TokenResponse = {
  access_token?: string;
  error?: 'authorization_pending' | 'slow_down' | 'expired_token' | 'access_denied' | string;
  error_description?: string;
};

// Step 2: poll until the user approves, denies, or the code expires.
// Resolves with the token, or rejects with a message the screen can show.
export async function pollForToken(
  code: DeviceCode,
  isCancelled: () => boolean,
): Promise<string> {
  let interval = Math.max(code.interval, 5) * 1000;
  const deadline = Date.now() + code.expires_in * 1000;
  while (Date.now() < deadline) {
    await new Promise((r) => setTimeout(r, interval));
    if (isCancelled()) throw new Error('cancelled');
    const json = await postForm<TokenResponse>('https://github.com/login/oauth/access_token', {
      client_id: GITHUB_CLIENT_ID,
      device_code: code.device_code,
      grant_type: 'urn:ietf:params:oauth:grant-type:device_code',
    });
    if (json.access_token) return json.access_token;
    if (json.error === 'authorization_pending') continue;
    if (json.error === 'slow_down') {
      interval += 5000;
      continue;
    }
    if (json.error === 'access_denied') throw new Error('You said no on GitHub. Try again when you are ready.');
    if (json.error === 'expired_token') throw new Error('The code expired. Start sign-in again.');
    throw new Error(json.error_description ?? 'Sign-in failed. Try again.');
  }
  throw new Error('The code expired. Start sign-in again.');
}

export async function saveToken(token: string): Promise<void> {
  await SecureStore.setItemAsync(TOKEN_KEY, token);
}

export async function getToken(): Promise<string | null> {
  return SecureStore.getItemAsync(TOKEN_KEY);
}

export async function signOut(): Promise<void> {
  await SecureStore.deleteItemAsync(TOKEN_KEY);
}
