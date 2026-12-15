import { describe, expect, it } from 'vitest';
import { LICENCE_ISSUED_ENTRY_ID, licenceHistoryEntries } from '@/lib/licenseHistory';

describe('licence action history', () => {
  it('shows the issue of a licence that has no recorded actions', () => {
    const entries = licenceHistoryEntries({ issued_at: '2026-12-14T10:55:59Z' }, []);
    expect(entries).toHaveLength(1);
    expect(entries[0]).toMatchObject({ id: LICENCE_ISSUED_ENTRY_ID, issued: true, created_at: '2026-12-14T10:55:59Z' });
  });

  it('keeps recorded actions first and the issue last', () => {
    const actions = [{ id: 'a2', action_type: 'reinstate', created_at: '2027-02-01T00:00:00Z' }, { id: 'a1', action_type: 'suspend', created_at: '2027-01-01T00:00:00Z' }];
    expect(licenceHistoryEntries({ issued_at: '2026-12-14T10:55:59Z' }, actions).map((e) => e.id)).toEqual(['a2', 'a1', LICENCE_ISSUED_ENTRY_ID]);
  });

  it('adds nothing when the issue date is unknown', () => {
    expect(licenceHistoryEntries({ issued_at: null }, [])).toEqual([]);
  });
});
