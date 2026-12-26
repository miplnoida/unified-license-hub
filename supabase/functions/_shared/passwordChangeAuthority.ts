/** Inspect only a bearer token already validated with Auth.getUser(). */
export function isPasswordLinkToken(validatedToken: string): boolean {
  try {
    const part = validatedToken.split('.')[1];
    if (!part) return false;
    const claims = JSON.parse(atob(part.replace(/-/g, '+').replace(/_/g, '/').padEnd(Math.ceil(part.length / 4) * 4, '=')));
    const methods = claims.amr;
    const allowed = new Set(['otp', 'recovery', 'magiclink', 'invite', 'email/signup']);
    return Array.isArray(methods) && methods.length > 0 && methods.every((entry: { method?: unknown } | string) => {
      const method = typeof entry === 'string' ? entry : entry?.method;
      return typeof method === 'string' && allowed.has(method);
    });
  } catch { return false; }
}

const FRESH_SIGN_IN_SECONDS = 15 * 60;

/** True when this session was opened with a password in the last 15 minutes. */
export function signedInRecently(validatedToken: string, now = Date.now() / 1000): boolean {
  try {
    const part = validatedToken.split('.')[1].replace(/-/g, '+').replace(/_/g, '/');
    const claims = JSON.parse(atob(part.padEnd(Math.ceil(part.length / 4) * 4, '=')));
    return Array.isArray(claims.amr) && claims.amr.some((e: { method?: unknown; timestamp?: unknown }) =>
      e?.method === 'password' && typeof e.timestamp === 'number' && now >= e.timestamp && now - e.timestamp <= FRESH_SIGN_IN_SECONDS);
  } catch { return false; }
}

/**
 * Who must type the current password. A verified emailed link does not. Someone sent straight from
 * sign-in to a required change has just typed it, so the published screen that does not ask again
 * keeps working for 15 minutes. Everyone else must give it.
 */
export function passwordChangeRequirement(
  validatedToken: string, currentPassword?: string, changeRequired = false,
): 'recovery' | 'verify' | 'just_signed_in' | 'missing' {
  if (isPasswordLinkToken(validatedToken)) return 'recovery';
  if (currentPassword) return 'verify';
  return changeRequired && signedInRecently(validatedToken) ? 'just_signed_in' : 'missing';
}
