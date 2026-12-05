import { useFocusEffect } from 'expo-router';
import { useCallback, useEffect, useState } from 'react';

import type { Commit } from '../data/types';
import { type CardState, errorText, loadCards, loadTimeline } from './repos';

// Repo cards for the home screen. Reloads each time the screen comes into view.
export function useCards() {
  const [cards, setCards] = useState<CardState[] | null>(null);
  const [refreshing, setRefreshing] = useState(false);

  const reload = useCallback(async () => {
    setRefreshing(true);
    try {
      setCards(await loadCards());
    } finally {
      setRefreshing(false);
    }
  }, []);

  useFocusEffect(
    useCallback(() => {
      reload();
    }, [reload]),
  );

  return { cards, refreshing, reload };
}

type TimelineState =
  | { status: 'loading'; name: string; commits: Commit[]; error: null }
  | { status: 'ready'; name: string; commits: Commit[]; error: null }
  | { status: 'error'; name: string; commits: Commit[]; error: string };

export function useTimeline(id: string) {
  const [state, setState] = useState<TimelineState>({ status: 'loading', name: '', commits: [], error: null });

  const load = useCallback(async () => {
    setState((s) => ({ ...s, status: 'loading', error: null }));
    try {
      const r = await loadTimeline(id);
      setState({ status: 'ready', name: r.name, commits: r.commits, error: null });
    } catch (e) {
      setState((s) => ({ status: 'error', name: s.name, commits: [], error: errorText(e) }));
    }
  }, [id]);

  useEffect(() => {
    load();
  }, [load]);

  return { ...state, reload: load };
}
