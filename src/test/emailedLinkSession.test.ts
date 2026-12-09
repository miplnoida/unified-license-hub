import { describe, expect, it } from 'vitest';
import { isEmailedLinkSession } from '@/lib/passwordRecoveryExit';

const enc = (o: unknown) => btoa(JSON.stringify(o)).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
const sessionWith = (amr: unknown) => ({ access_token: `${enc({ alg: 'HS256' })}.${enc({ sub: 'u', amr })}.sig` });

describe('a password-reset link is not a portal sign-in', () => {
  it('treats a session opened from an emailed link as not signed in', () => {
    expect(isEmailedLinkSession(sessionWith([{ method: 'otp', timestamp: 1 }]))).toBe(true);
    expect(isEmailedLinkSession(sessionWith([{ method: 'recovery', timestamp: 1 }]))).toBe(true);
  });

  it('accepts a session that signed in with a password', () => {
    expect(isEmailedLinkSession(sessionWith([{ method: 'password', timestamp: 1 }]))).toBe(false);
    expect(isEmailedLinkSession(sessionWith([{ method: 'otp', timestamp: 1 }, { method: 'password', timestamp: 2 }]))).toBe(false);
  });

  it('does not reject sessions it cannot classify', () => {
    expect(isEmailedLinkSession(null)).toBe(false);
    expect(isEmailedLinkSession({ access_token: 'not-a-token' })).toBe(false);
    expect(isEmailedLinkSession(sessionWith(undefined))).toBe(false);
    expect(isEmailedLinkSession(sessionWith([]))).toBe(false);
  });
});
