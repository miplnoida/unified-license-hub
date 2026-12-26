// What the sign-in service stores is never the password a person types. Every password is first
// turned into a value only this server can calculate (keyed with PASSWORD_SEAL_KEY). Sending a
// person's real password straight to the sign-in service fails for accounts already sealed.
// Dormant legacy accounts and upstream password writes still require platform-level protection;
// this transformation alone does not close those independently reachable authentication routes.
//
// The sign-in service then keeps only a bcrypt hash of that value: nothing stored can be turned back
// into a password, and the key alone reveals none.
//
// PASSWORD_SEAL_KEY must be kept: losing it means everyone has to reset their password.
// To change it, put the old value in PASSWORD_SEAL_KEY_PREVIOUS: each account moves to the new key at
// its next sign-in. An account whose password was set before sealing is converted the same way.
// Without a key no password is accepted, set or checked, so a missing setting can never weaken one.

const serverSetting = (name: string): string => (globalThis as { Deno?: { env: { get(name: string): string | undefined } } }).Deno?.env.get(name) ?? "";

export async function sealWithKey(password: string, key: string): Promise<string> {
  const enc = new TextEncoder();
  const k = await crypto.subtle.importKey("raw", enc.encode(key), { name: "HMAC", hash: "SHA-256" }, false, ["sign"]);
  const mac = new Uint8Array(await crypto.subtle.sign("HMAC", k, enc.encode(`olras-password:v1:${password}`)));
  const b64 = btoa(String.fromCharCode(...mac)).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
  // The prefix satisfies any upper, lower, digit and symbol rule of the sign-in service.
  return `Aa1!${b64}`;
}

export class PasswordKeyMissing extends Error {
  constructor() { super("Passwords cannot be set or checked right now. Please contact the administrator."); }
}

/** Throws PasswordKeyMissing when the server key is not set. */
export async function sealPassword(password: string, key = serverSetting("PASSWORD_SEAL_KEY")): Promise<string> {
  if (key.length < 32) throw new PasswordKeyMissing();
  return await sealWithKey(password, key);
}

/** Older forms an account may still have: sealed with the previous key, then the password itself. */
export async function olderForms(password: string, previousKey = serverSetting("PASSWORD_SEAL_KEY_PREVIOUS")): Promise<string[]> {
  return previousKey.length >= 32 ? [await sealWithKey(password, previousKey), password] : [password];
}

export const KNOWN_WEAK_PASSWORD = "This password is known to be weak and easy to guess. Please choose a different one.";

/**
 * The sign-in service can no longer see the real password, so the public breach list is checked here.
 * Only the first five characters of a fingerprint are sent. An unreachable list does not block anyone.
 */
export async function isBreachedPassword(password: string, fetcher: typeof fetch = fetch): Promise<boolean> {
  const stop = new AbortController();
  const timer = setTimeout(() => stop.abort(), 4000);
  try {
    const digest = await crypto.subtle.digest("SHA-1", new TextEncoder().encode(password));
    const hash = Array.from(new Uint8Array(digest)).map((b) => b.toString(16).padStart(2, "0")).join("").toUpperCase();
    const res = await fetcher(`https://api.pwnedpasswords.com/range/${hash.slice(0, 5)}`, {
      headers: { "Add-Padding": "true" }, signal: stop.signal,
    });
    if (!res.ok) return false;
    return (await res.text()).split("\n").some((line) => {
      const [suffix, count] = line.trim().split(":");
      return suffix === hash.slice(5) && Number(count) > 0;
    });
  } catch {
    return false;
  } finally {
    clearTimeout(timer);
  }
}
