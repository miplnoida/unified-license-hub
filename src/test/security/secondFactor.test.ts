import { describe, expect, it, vi } from 'vitest';
import {
  recordSecondFactor,
  sessionBindingFromClaims,
  SECOND_FACTOR_TTL_MINUTES,
} from '../../../supabase/functions/_shared/secondFactor';

const USER = '11111111-1111-4111-8111-111111111111';
const SESSION = '22222222-2222-4222-8222-222222222222';
const OTP = '33333333-3333-4333-8333-333333333333';

describe('second sign-in check: session binding', () => {
  it('takes user, session and email from the token', () => {
    expect(sessionBindingFromClaims({ sub: USER, session_id: SESSION, email: ' Officer@Example.org ' })).toEqual({
      userId: USER, sessionId: SESSION, email: 'officer@example.org',
    });
  });
  it.each([
    [null],
    [{ sub: USER, email: 'a@b.c' }],
    [{ session_id: SESSION, email: 'a@b.c' }],
    [{ sub: USER, session_id: SESSION }],
    [{ sub: USER, session_id: 'not-a-session', email: 'a@b.c' }],
    [{ sub: 'service_role', session_id: SESSION, email: 'a@b.c' }],
  ])('refuses a token without a user, session or email: %j', (claims) => {
    expect(sessionBindingFromClaims(claims as never)).toBeNull();
  });
});

describe('second sign-in check: recording', () => {
  const binding = { userId: USER, sessionId: SESSION, email: 'a@b.c' };
  it('stores the check for exactly the token session with a 12 hour limit', async () => {
    const rpc = vi.fn().mockResolvedValue({ data: true, error: null });
    expect(await recordSecondFactor(rpc, binding, OTP)).toBe(true);
    expect(SECOND_FACTOR_TTL_MINUTES).toBe(720);
    expect(rpc).toHaveBeenCalledWith('second_factor_record', {
      _session_id: SESSION, _user_id: USER, _otp_id: OTP, _ttl_minutes: 720,
    });
  });
  it('is refused when the code was already used or the session record cannot be replaced', async () => {
    expect(await recordSecondFactor(vi.fn().mockResolvedValue({ data: false, error: null }), binding, OTP)).toBe(false);
  });
  it('is refused on a database error or a thrown failure', async () => {
    expect(await recordSecondFactor(vi.fn().mockResolvedValue({ data: true, error: { message: 'x' } }), binding, OTP)).toBe(false);
    expect(await recordSecondFactor(vi.fn().mockRejectedValue(new Error('down')), binding, OTP)).toBe(false);
  });
  it('is refused without a real code id and never reaches the database', async () => {
    const rpc = vi.fn();
    expect(await recordSecondFactor(rpc, binding, undefined)).toBe(false);
    expect(rpc).not.toHaveBeenCalled();
  });
});
