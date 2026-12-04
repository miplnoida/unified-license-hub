const KEY = 'olras.registration.binding';

/**
 * Random value kept by this browser and sent with registration code requests, so a verified
 * code only counts for the browser that asked for it. It is not a credential on its own.
 */
export function registrationBinding(): string {
  try {
    const existing = localStorage.getItem(KEY);
    if (existing && /^[A-Za-z0-9_-]{32,128}$/.test(existing)) return existing;
  } catch { /* storage unavailable: fall through to a per-page value */ }
  const bytes = new Uint8Array(32);
  crypto.getRandomValues(bytes);
  const value = Array.from(bytes).map((b) => b.toString(16).padStart(2, '0')).join('');
  try { localStorage.setItem(KEY, value); } catch { memoryValue = memoryValue || value; return memoryValue; }
  return value;
}
let memoryValue: string | null = null;
