import { useColorScheme } from 'react-native';

import { dark, laneDark, laneLight, light, type Palette } from './tokens';

export type Theme = {
  scheme: 'light' | 'dark';
  c: Palette;
  lanes: string[];
};

// Follows the device setting. The app has no in-app override yet.
export function useTheme(): Theme {
  const scheme = useColorScheme() === 'dark' ? 'dark' : 'light';
  return scheme === 'dark'
    ? { scheme, c: dark, lanes: laneDark }
    : { scheme, c: light, lanes: laneLight };
}
