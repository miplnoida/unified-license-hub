import { describe, expect, it } from 'vitest';
import { isDeactivatedAccount } from '@/lib/accountActiveGate';

describe('deactivated accounts lose an already-open session', () => {
  it('ends the session of an inactive account', () => {
    expect(isDeactivatedAccount({ status: 'inactive' })).toBe(true);
    expect(isDeactivatedAccount({ status: ' Inactive ' })).toBe(true);
  });
  it('keeps active accounts and unknown states signed in', () => {
    expect(isDeactivatedAccount({ status: 'active' })).toBe(false);
    expect(isDeactivatedAccount({ status: 'pending' })).toBe(false);
    expect(isDeactivatedAccount({})).toBe(false);
    expect(isDeactivatedAccount(null)).toBe(false);
  });
});
