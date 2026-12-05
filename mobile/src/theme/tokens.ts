// Design tokens, mirrored from DESIGN.md and the mobile design canvas.
// Light and dark values are hand-picked, never auto-brightened.

export type Palette = {
  ground: string;
  ink: string;
  muted: string;
  faint: string;
  card: string;
  line: string;
  shadow: string;
  seg: string;
  accent: string;
  accentInk: string;
  good: string;
  goodBg: string;
  recent: string;
  recentBg: string;
  warn: string;
  warnBg: string;
  crit: string;
  pubInk: string;
  pubBg: string;
  privInk: string;
  privBg: string;
};

export const light: Palette = {
  ground: '#FBF5EC',
  ink: '#231E1A',
  muted: '#6E6358',
  faint: '#9A8F82',
  card: '#FFFFFF',
  line: '#EFE6D8',
  shadow: 'rgba(35,30,26,0.3)',
  seg: '#F1E9DB',
  accent: '#5B4FD6',
  accentInk: '#FFFFFF',
  good: '#287954',
  goodBg: '#E6F2EC',
  recent: '#1B7489',
  recentBg: '#E3F1F5',
  warn: '#975B0D',
  warnBg: '#FBF1E0',
  crit: '#B83729',
  pubInk: '#1B7489',
  pubBg: '#E3F1F5',
  privInk: '#5B4FD6',
  privBg: '#ECEAFB',
};

export const dark: Palette = {
  ground: '#17120F',
  ink: '#F3EADF',
  muted: '#A89B8C',
  faint: '#7D7065',
  card: '#221C18',
  line: '#3A3029',
  shadow: 'rgba(0,0,0,0.5)',
  seg: '#2A221D',
  accent: '#6F63E6',
  accentInk: '#FFFFFF',
  good: '#5BC18F',
  goodBg: '#17302A',
  recent: '#5CC0D8',
  recentBg: '#15333B',
  warn: '#E8A94A',
  warnBg: '#3D2E12',
  crit: '#F0806F',
  pubInk: '#7CC9DC',
  pubBg: '#15333B',
  privInk: '#B7B1FF',
  privBg: '#2A2750',
};

// Branch colours. A colour belongs to a branch, never to a status.
// Index 0 is always the repo's default branch.
export const laneLight = [
  '#2F6FD9', '#B3389F', '#E0532F', '#219AB0', '#C38611',
  '#2F8F5B', '#3C6FD1', '#8E5B2E', '#7F9A1E', '#C2416B',
];
export const laneDark = [
  '#78A9F4', '#DB78C9', '#F08A58', '#52D9C8', '#E0C85A',
  '#6BCB94', '#7FA6F0', '#C99467', '#B6CC5A', '#EE7FA0',
];

export const radius = { card: 18, pill: 999, row: 14 };
export const space = { xs: 4, sm: 8, md: 12, lg: 16, xl: 24 };
