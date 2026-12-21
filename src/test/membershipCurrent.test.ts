import { describe, it, expect } from 'vitest';
import { isMembershipCurrent } from '@/lib/returns/membershipCurrent';

const NOW = new Date('2026-12-21T07:00:00Z').getTime();

describe('institution membership in force', () => {
  it('accepts an approved membership that has started and has no end', () => {
    expect(isMembershipCurrent({ status: 'APPROVED', effective_from: '2026-08-23T13:08:23Z', effective_to: null }, NOW)).toBe(true);
    expect(isMembershipCurrent({ status: 'approved', effective_from: null, effective_to: null }, NOW)).toBe(true);
  });

  it('refuses access that starts in the future', () => {
    expect(isMembershipCurrent({ status: 'APPROVED', effective_from: '2026-12-22T07:18:42Z', effective_to: null }, NOW)).toBe(false);
  });

  it('refuses access that has ended or expired', () => {
    expect(isMembershipCurrent({ status: 'APPROVED', effective_from: '2026-08-23T13:08:23Z', effective_to: '2026-12-21T06:59:59Z' }, NOW)).toBe(false);
    expect(isMembershipCurrent({ status: 'APPROVED', effective_from: '2026-08-23T13:08:23Z', effective_to: '2026-12-21T07:00:00Z' }, NOW)).toBe(false);
  });

  it('refuses a membership that is not approved', () => {
    expect(isMembershipCurrent({ status: 'REVOKED', effective_from: '2026-08-23T13:08:23Z', effective_to: null }, NOW)).toBe(false);
    expect(isMembershipCurrent({ status: null }, NOW)).toBe(false);
  });
});
