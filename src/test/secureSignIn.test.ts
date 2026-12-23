import { describe, expect, it, vi, beforeEach } from 'vitest';

const invoke = vi.fn();
vi.mock('@/integrations/supabase/client', () => ({ supabase: { functions: { invoke: (...a: unknown[]) => invoke(...a) } } }));

import { secureSignIn, signInRefusalMessage, SIGN_IN_UNAVAILABLE } from '@/lib/secureSignIn';

const word = (m: string | undefined) => (/user is banned/i.test(m ?? '') ? 'This account has been deactivated.' : (m ?? ''));

describe('server sign-in step', () => {
  beforeEach(() => { invoke.mockReset(); });

  it('sends the password only to the server sign-in step', async () => {
    invoke.mockResolvedValue({ data: { ok: true, access_token: 'a', refresh_token: 'r' }, error: null });
    const r = await secureSignIn('officer@example.org', 'pw');
    expect(invoke).toHaveBeenCalledWith('secure-sign-in', { body: { email: 'officer@example.org', password: 'pw' } });
    expect(r).toEqual({ ok: true, access_token: 'a', refresh_token: 'r' });
  });

  it('asks only for confirmation when checking the current password', async () => {
    invoke.mockResolvedValue({ data: { ok: true, verified: true }, error: null });
    await secureSignIn('officer@example.org', 'pw', true);
    expect(invoke).toHaveBeenCalledWith('secure-sign-in', { body: { email: 'officer@example.org', password: 'pw', verify_only: true } });
  });

  it('shows the lock message exactly as the server words it', () => {
    const msg = 'Too many unsuccessful sign-in attempts. Please try again in 15 minutes, or reset your password.';
    expect(signInRefusalMessage({ ok: false, code: 'locked', message: msg }, word)).toBe(msg);
  });

  it('shows the same generic message for a wrong password and an unknown address', () => {
    const r = { ok: false as const, code: 'invalid_credentials', message: 'Invalid email or password.' };
    expect(signInRefusalMessage(r, word)).toBe('Invalid email or password.');
  });

  it('keeps the plain deactivated-account wording', () => {
    expect(signInRefusalMessage({ ok: false, code: 'refused', upstream_status: 400, upstream_message: 'User is banned' }, word))
      .toBe('This account has been deactivated.');
  });

  it('never signs in when the server step cannot be reached', async () => {
    invoke.mockImplementation(() => Promise.reject(new Error('network')));
    const r = await secureSignIn('officer@example.org', 'pw');
    expect(r).toEqual({ ok: false, code: 'sign_in_unavailable', message: SIGN_IN_UNAVAILABLE });
  });
});
