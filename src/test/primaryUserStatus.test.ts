import { describe, expect, it } from 'vitest';
import { hasCurrentPrimaryUserLink } from '@/lib/primaryUserStatus';

const now = new Date('2026-12-02T10:00:00Z');
const past = '2026-11-01T00:00:00Z';
const future = '2026-12-10T00:00:00Z';

describe('Primary User label (DEF-E4-23)', () => {
  it('an ordinary applicant with no institution link is not a Primary User', () => {
    expect(hasCurrentPrimaryUserLink([], now)).toBe(false);
    expect(hasCurrentPrimaryUserLink(null, now)).toBe(false);
  });
  it('an active Primary User link counts', () => {
    expect(hasCurrentPrimaryUserLink([{ access_type: 'primary_user', is_active: true, start_date: past, end_date: null }], now)).toBe(true);
  });
  it('a Secondary User is not a Primary User', () => {
    expect(hasCurrentPrimaryUserLink([{ access_type: 'secondary_contact', is_active: true, start_date: past }], now)).toBe(false);
  });
  it('a replaced Primary User (ended link) is not a Primary User', () => {
    expect(hasCurrentPrimaryUserLink([{ access_type: 'primary_user', is_active: false, start_date: past, end_date: past }], now)).toBe(false);
  });
  it('an expired or future-dated link does not count', () => {
    expect(hasCurrentPrimaryUserLink([{ access_type: 'primary_user', is_active: true, start_date: past, end_date: past }], now)).toBe(false);
    expect(hasCurrentPrimaryUserLink([{ access_type: 'primary_user', is_active: true, start_date: future }], now)).toBe(false);
  });
});
