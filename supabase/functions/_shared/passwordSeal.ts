// What the sign-in service stores is never the password a person types. Every password is first
// turned into a value only this server can calculate (keyed with PASSWORD_SEAL_KEY). Sending a
// person's real password straight to the sign-in service therefore never works, so its public
// address cannot be used to guess passwords around the account lock.
//
// PASSWORD_SEAL_KEY must be kept: losing it means everyone has to reset their password.
// An account whose password was set before this change is converted at its next sign-in.

// deno-lint-ignore no-explicit-any
const serverSetting = (name: string): string => (globalThis as any).Deno?.env.get(name) ?? "";

export async function sealWithKey(password: string, key: string): Promise<string> {
  const enc = new TextEncoder();
  const k = await crypto.subtle.importKey("raw", enc.encode(key), { name: "HMAC", hash: "SHA-256" }, false, ["sign"]);
  const mac = new Uint8Array(await crypto.subtle.sign("HMAC", k, enc.encode(`olras-password:v1:${password}`)));
  const b64 = btoa(String.fromCharCode(...mac)).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
  // The prefix satisfies any upper, lower, digit and symbol rule of the sign-in service.
  return `Aa1!${b64}`;
}

/** Null when the key is not set: callers then store the password as before, so sign-in keeps working. */
export async function sealPassword(password: string): Promise<string | null> {
  const key = serverSetting("PASSWORD_SEAL_KEY");
  return key.length >= 32 ? await sealWithKey(password, key) : null;
}
export const sealedOrPlain = async (password: string): Promise<string> => (await sealPassword(password)) ?? password;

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
