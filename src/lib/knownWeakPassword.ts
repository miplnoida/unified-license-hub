/**
 * Early check for passwords that appear in public breach lists — the same
 * reason the account service refuses them at submission. Only the first five
 * characters of the password's SHA-1 fingerprint leave the browser
 * (k-anonymity); the password itself is never sent. The server remains the
 * authority: when the list cannot be reached this returns null and the
 * applicant is not blocked here.
 */
export const KNOWN_WEAK_PASSWORD_MESSAGE =
  'This password is known to be weak and easy to guess. Please choose a different one.';

const RANGE_URL = 'https://api.pwnedpasswords.com/range/';

export function isKnownWeakPasswordRejection(message: string | null | undefined): boolean {
  return /known to be weak|easy to guess|pwned|weak_password/i.test(message ?? '');
}

async function sha1Hex(text: string): Promise<string> {
  const digest = await crypto.subtle.digest('SHA-1', new TextEncoder().encode(text));
  return Array.from(new Uint8Array(digest)).map(b => b.toString(16).padStart(2, '0')).join('').toUpperCase();
}

/** true = listed as breached, false = not listed, null = could not be checked. */
export async function knownWeakPassword(
  password: string,
  fetcher: typeof fetch = fetch,
  timeoutMs = 4000,
): Promise<boolean | null> {
  if (!password) return false;
  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(), timeoutMs);
  try {
    const hash = await sha1Hex(password);
    const response = await fetcher(`${RANGE_URL}${hash.slice(0, 5)}`, {
      signal: controller.signal,
      headers: { 'Add-Padding': 'true' },
    });
    if (!response.ok) return null;
    const suffix = hash.slice(5);
    return (await response.text()).split('\n').some(line => {
      const [candidate, count] = line.trim().split(':');
      return candidate === suffix && Number(count) > 0;
    });
  } catch {
    return null;
  } finally {
    clearTimeout(timer);
  }
}
