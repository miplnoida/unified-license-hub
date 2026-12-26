import { supabase } from '@/integrations/supabase/client';

/**
 * Every password check the app makes goes through the server sign-in step, which
 * counts wrong passwords and enforces the temporary account lock. The browser
 * never talks to the sign-in service with a password directly.
 */
export type SecureSignInResult =
  | { ok: true; access_token?: string; refresh_token?: string; verified?: boolean }
  | { ok: false; code: 'invalid_credentials' | 'locked' | 'challenge_required' | 'refused' | 'sign_in_unavailable' | string;
      message?: string; upstream_status?: number; upstream_message?: string };

export const SIGN_IN_UNAVAILABLE = 'Sign-in is temporarily unavailable. Please try again shortly.';

export async function secureSignIn(email: string, password: string, verifyOnly = false, captchaVerificationId?: string | null): Promise<SecureSignInResult> {
  try {
    const { data, error } = await supabase.functions.invoke('secure-sign-in', {
      body: {
        email, password,
        ...(verifyOnly ? { verify_only: true } : {}),
        ...(captchaVerificationId ? { captcha_verification_id: captchaVerificationId } : {}),
      },
    });
    let result = (data as SecureSignInResult | null) ?? null;
    if (error) {
      const ctx = (error as { context?: { json?: () => Promise<unknown> } }).context;
      try { result = ((await ctx?.json?.()) as SecureSignInResult) ?? null; } catch { result = null; }
    }
    if (!result || typeof result !== 'object') return { ok: false, code: 'sign_in_unavailable', message: SIGN_IN_UNAVAILABLE };
    return result;
  } catch {
    return { ok: false, code: 'sign_in_unavailable', message: SIGN_IN_UNAVAILABLE };
  }
}

/** What the person is told. Wrong password, unknown address and lock never differ by account. */
export function signInRefusalMessage(
  r: Extract<SecureSignInResult, { ok: false }>,
  wordUpstream: (message: string | undefined, status?: number) => string,
): string {
  if (r.code === 'refused') return wordUpstream(r.upstream_message, r.upstream_status);
  return r.message || SIGN_IN_UNAVAILABLE;
}
