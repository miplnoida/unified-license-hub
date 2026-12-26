import { useCallback, useState } from 'react';

const kept = new Map<string, string>();

/** Called at sign-out, so the next person at this computer never sees the last person's searches. */
export const forgetPrivateSearches = () => kept.clear();

/**
 * Search words typed on a register (names, emails, national IDs) are personal data, so they are
 * kept in memory only, never in the page address, where history, shared links and access logs would
 * hold them. An address that still carries a search (an older link) is honoured once.
 */
export function usePrivateSearch(screen: string, initial = ''): [string, (value: string) => void] {
  const [value, setValue] = useState(() => initial || kept.get(screen) || '');
  const set = useCallback((next: string) => {
    setValue(next);
    if (next) kept.set(screen, next); else kept.delete(screen);
  }, [screen]);
  return [value, set];
}
