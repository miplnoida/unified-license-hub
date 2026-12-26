import { describe, expect, it, vi } from 'vitest';
import { rowsForPerson } from '../../supabase/functions/_shared/manualRunScope';

const rows = [{ id: 1, e: 'mine' }, { id: 2, e: 'other' }, { id: 3, e: null }, { id: 4, e: 'mine' }];
const args = (r: { id: number; e: string | null }) => (r.e ? { _entity_id: r.e } : null);

describe('a background run started by a person', () => {
  it('covers only records that person may read; the schedule covers everything', async () => {
    const rpc = vi.fn(async (_rule: string, a: Record<string, unknown>) => ({ data: a._entity_id === 'mine', error: null }));
    expect((await rowsForPerson({ rpc }, 'officer', rows, 'can_read', args)).map((r) => r.id)).toEqual([1, 4]);
    expect(rpc).toHaveBeenCalledTimes(2);
    expect((await rowsForPerson({ rpc }, null, rows, 'can_read', args)).map((r) => r.id)).toEqual([1, 2, 3, 4]);
  });
  it('leaves a record out when its access check cannot be made', async () => {
    const rpc = async () => ({ data: null, error: { message: 'down' } });
    expect(await rowsForPerson({ rpc }, 'officer', rows, 'can_read', args)).toEqual([]);
  });
});
