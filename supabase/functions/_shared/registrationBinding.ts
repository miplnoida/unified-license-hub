// Registration codes are tied to the browser that asked for them: the browser keeps a random
// value, the code record keeps only its hash, and a verified code counts only for a request
// that presents the same value. A code read from someone's mailbox is useless elsewhere.

/**
 * Screens published before this rule do not send a value, so their code records carry no hash
 * and are still accepted. Set to true once the updated screens are published.
 */
export const REGISTRATION_BINDING_REQUIRED = false;

export async function bindingHash(value: unknown): Promise<string | null> {
  if (typeof value !== "string" || !/^[A-Za-z0-9_-]{32,128}$/.test(value)) return null;
  const buf = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(`registration-binding:${value}`));
  return Array.from(new Uint8Array(buf)).map((b) => b.toString(16).padStart(2, "0")).join("");
}

/** Whether a code record may be used by a request presenting `presentedHash`. */
export function bindingAccepts(storedHash: string | null | undefined, presentedHash: string | null): boolean {
  if (storedHash) return presentedHash === storedHash;
  return !REGISTRATION_BINDING_REQUIRED;
}
