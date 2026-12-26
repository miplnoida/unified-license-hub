import { describe, expect, it } from 'vitest';
import { passwordChangeRequirement } from '../../supabase/functions/_shared/passwordChangeAuthority';

const token = (amr: unknown) => `header.${btoa(JSON.stringify({ amr }))}.signature`;
describe('server password-change authority after bearer validation', () => {
  it('refuses an ordinary session without its current password', () => {
    expect(passwordChangeRequirement(token([{ method: 'password' }]))).toBe('missing');
  });
  it('requires reauthentication even when a current password is supplied', () => {
    expect(passwordChangeRequirement(token([{ method: 'password' }]), 'Current42!')).toBe('verify');
  });
  it('does not require a current password for a verified recovery link', () => {
    expect(passwordChangeRequirement(token([{ method: 'recovery' }]))).toBe('recovery');
    expect(passwordChangeRequirement(token([{ method: 'otp' }]))).toBe('recovery');
  });
  it('never treats an ordinary password session with a code step as recovery', () => {
    expect(passwordChangeRequirement(token([{ method: 'password' }, { method: 'otp' }]))).toBe('missing');
  });
  it('fails closed for missing, malformed and unknown authentication methods', () => {
    for (const value of ['', 'a.!.b', token([]), token([{ method: 'sso' }]), token(null)]) {
      expect(passwordChangeRequirement(value)).toBe('missing');
    }
  });
  it('accepts a required change straight after sign-in, and only then', () => {
    const now = Math.floor(Date.now() / 1000);
    const fresh = token([{ method: 'password', timestamp: now - 60 }]);
    expect(passwordChangeRequirement(fresh, undefined, true)).toBe('just_signed_in');
    expect(passwordChangeRequirement(fresh, undefined, false)).toBe('missing');
    expect(passwordChangeRequirement(token([{ method: 'password', timestamp: now - 3600 }]), undefined, true)).toBe('missing');
    expect(passwordChangeRequirement(token([{ method: 'password', timestamp: now + 3600 }]), undefined, true)).toBe('missing');
  });
});
