// Short relative ages for lists: "3h", "2d", "just now".
export function shortAge(iso: string | null | undefined, now = Date.now()): string {
  if (!iso) return '';
  const seconds = Math.max(0, Math.round((now - Date.parse(iso)) / 1000));
  if (seconds < 60) return 'just now';
  const minutes = Math.round(seconds / 60);
  if (minutes < 60) return `${minutes}m`;
  const hours = Math.round(minutes / 60);
  if (hours < 24) return `${hours}h`;
  const days = Math.round(hours / 24);
  if (days < 30) return `${days}d`;
  const months = Math.round(days / 30);
  if (months < 12) return `${months}mo`;
  return `${Math.round(months / 12)}y`;
}

// "3h ago" for sentences; "just now" stays as it is.
export function agoPhrase(iso: string | null | undefined, now = Date.now()): string {
  const short = shortAge(iso, now);
  return short === 'just now' || short === '' ? 'just now' : `${short} ago`;
}
