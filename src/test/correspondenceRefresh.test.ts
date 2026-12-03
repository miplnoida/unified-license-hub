import { describe, it, expect } from 'vitest';
import { QueryClient } from '@tanstack/react-query';
import { correspondenceMutationKeys } from '@/hooks/useCorrespondence';

describe('correspondence refresh after a reply or dispatch', () => {
  it('marks the conversation, case header, queue, list and feed stale, and leaves other threads alone', async () => {
    const qc = new QueryClient();
    const seeded: unknown[][] = [
      ['correspondence-thread', 't1'],
      ['correspondence-thread-case', 't1'],
      ['correspondence-work-queue', { state: 'open' }, 0, 50],
      ['correspondence-threads', {}],
      ['correspondence-feed', {}, 0, 50],
      ['correspondence-thread', 't2'],
      ['correspondence-thread-case', 't2'],
    ];
    for (const k of seeded) qc.setQueryData(k, 'cached');
    for (const queryKey of correspondenceMutationKeys('t1')) await qc.invalidateQueries({ queryKey });
    const stale = (k: unknown[]) => qc.getQueryState(k)?.isInvalidated;
    for (const k of seeded.slice(0, 5)) expect(stale(k)).toBe(true);
    expect(stale(['correspondence-thread', 't2'])).toBe(false);
    expect(stale(['correspondence-thread-case', 't2'])).toBe(false);
  });
});
