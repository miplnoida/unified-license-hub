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

/** Recovery is the only exception; forced temporary-password changes still reauthenticate. */
export function passwordChangeRequirement(validatedToken: string, currentPassword?: string): 'recovery' | 'verify' | 'missing' {
  if (isPasswordLinkToken(validatedToken)) return 'recovery';
  return currentPassword ? 'verify' : 'missing';
}