import { supabase } from '@/integrations/supabase/client';

/** Recovery sessions are not a completed sign-in. Discard them before leaving. */
export async function endPasswordRecoverySession() {
  const { error } = await supabase.auth.signOut({ scope: 'local' });
  if (error) throw error;
  const { data, error: sessionError } = await supabase.auth.getSession();
  if (sessionError) throw sessionError;
  if (data.session) throw new Error('Password-reset session is still active');
}

export async function leavePasswordRecovery(destination: '/login' | '/forgot-password') {
  await endPasswordRecoverySession();
  // A full navigation also discards any portal state hydrated before sign-out.
  window.location.replace(destination);
}

/** Sign-in methods that come from an emailed one-time link rather than the person's own credentials. */
const EMAILED_LINK_METHODS = new Set(['otp', 'recovery', 'magiclink', 'invite', 'email/signup']);

function tokenClaims(accessToken: string | null | undefined): Record<string, unknown> | null {
  const part = accessToken?.split('.')[1];
  if (!part) return null;
  try {
    const padded = part.replace(/-/g, '+').replace(/_/g, '/').padEnd(Math.ceil(part.length / 4) * 4, '=');
    const claims: unknown = JSON.parse(atob(padded));
    return typeof claims === 'object' && claims !== null ? (claims as Record<string, unknown>) : null;
  } catch {
    return null;
  }
}

/**
 * True when the session exists only because an emailed one-time link (password reset,
 * password setup) was opened. Such a session may set a password on /reset-password,
 * but it is never a portal sign-in: the portal opens only after signing in with credentials.
 */
export function isEmailedLinkSession(session: { access_token?: string | null } | null | undefined): boolean {
  const amr = tokenClaims(session?.access_token)?.amr;
  if (!Array.isArray(amr) || amr.length === 0) return false;
  return amr.every((entry) => {
    const method = typeof entry === 'string' ? entry : (entry as { method?: unknown } | null)?.method;
    return typeof method === 'string' && EMAILED_LINK_METHODS.has(method);
  });
}
