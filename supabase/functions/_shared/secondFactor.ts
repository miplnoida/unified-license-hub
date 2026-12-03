// Server-side second sign-in check: pure decisions shared by the code sender
// and verifier. A sign-in code is always bound to the caller's own verified
// token: the email and the session come from the token, never the request.

const UUID_RE = /^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i;

/** How long a completed check stays valid for one session. */
export const SECOND_FACTOR_TTL_MINUTES = 720;

export interface SessionBinding {
  userId: string;
  sessionId: string;
  email: string;
}

/**
 * Reads the binding from verified token claims. Returns null unless the token
 * names a user, a session and an email: a token without a session (a backend
 * credential, an anonymous key) can never complete or request a sign-in check.
 */
export function sessionBindingFromClaims(claims: Record<string, unknown> | null | undefined): SessionBinding | null {
  if (!claims) return null;
  const userId = typeof claims.sub === 'string' ? claims.sub : '';
  const sessionId = typeof claims.session_id === 'string' ? claims.session_id : '';
  const email = typeof claims.email === 'string' ? claims.email.trim().toLowerCase() : '';
  if (!UUID_RE.test(userId) || !UUID_RE.test(sessionId) || !email) return null;
  return { userId, sessionId, email };
}

export type RecordRpc = (
  fn: string,
  args: Record<string, unknown>,
) => PromiseLike<{ data: unknown; error: unknown }>;

/**
 * Stores the completed check for exactly this session. False when the code was
 * already used for another session, when this session already holds a live or
 * revoked record, or on any failure: anything not positively stored is refused.
 */
export async function recordSecondFactor(rpc: RecordRpc, binding: SessionBinding, otpId: unknown): Promise<boolean> {
  if (typeof otpId !== 'string' || !UUID_RE.test(otpId)) return false;
  try {
    const { data, error } = await rpc('second_factor_record', {
      _session_id: binding.sessionId,
      _user_id: binding.userId,
      _otp_id: otpId,
      _ttl_minutes: SECOND_FACTOR_TTL_MINUTES,
    });
    return !error && data === true;
  } catch {
    return false;
  }
}
