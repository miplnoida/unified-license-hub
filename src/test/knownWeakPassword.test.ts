import { describe, it, expect, vi } from 'vitest';
import { knownWeakPassword, isKnownWeakPasswordRejection } from '@/lib/knownWeakPassword';

// SHA-1("Password@123") is computed at runtime so the fixture matches the real fingerprint.
async function sha1(text: string) {
  const d = await crypto.subtle.digest('SHA-1', new TextEncoder().encode(text));
  return Array.from(new Uint8Array(d)).map(b => b.toString(16).padStart(2, '0')).join('').toUpperCase();
}
const reply = (body: string, ok = true) => vi.fn(async () => ({ ok, text: async () => body })) as unknown as typeof fetch;

describe('early check for passwords the account service refuses', () => {
  it('flags a password found in the breach list and sends only a five-character prefix', async () => {
    const hash = await sha1('Password@123');
    const fetcher = reply(`0000000000000000000000000000000000A:3\r\n${hash.slice(5)}:1200\r\n`);
    expect(await knownWeakPassword('Password@123', fetcher)).toBe(true);
    const url = String((fetcher as unknown as ReturnType<typeof vi.fn>).mock.calls[0][0]);
    expect(url.endsWith(`/range/${hash.slice(0, 5)}`)).toBe(true);
    expect(url).not.toContain('Password');
  });
  it('accepts a password that is not listed, and ignores padding rows', async () => {
    const hash = await sha1('Zq7!veranda-Lumen42');
    expect(await knownWeakPassword('Zq7!veranda-Lumen42', reply(`${hash.slice(5)}:0\r\nABC:5`))).toBe(false);
  });
  it('does not block the applicant when the list cannot be reached', async () => {
    expect(await knownWeakPassword('Password@123', reply('', false))).toBeNull();
    const failing = vi.fn(async () => { throw new Error('offline'); }) as unknown as typeof fetch;
    expect(await knownWeakPassword('Password@123', failing)).toBeNull();
  });
  it('recognises the refusal returned at submission', () => {
    expect(isKnownWeakPasswordRejection('Password is known to be weak and easy to guess, please choose a different one.')).toBe(true);
    expect(isKnownWeakPasswordRejection('Username is already taken')).toBe(false);
  });
});
