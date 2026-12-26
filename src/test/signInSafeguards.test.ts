import { describe, expect, it } from 'vitest';
import { isBreachedPassword, olderForms, sealPassword, sealWithKey } from '../../supabase/functions/_shared/passwordSeal';
import { callerAddress, networkOf, sourceKey } from '../../supabase/functions/_shared/requestSource';
import { ownsAddress } from '../../supabase/functions/_shared/registrationAccount';

const KEY = 'k'.repeat(64);

describe('sealed passwords', () => {
  it('never give the sign-in service the real password, and depend on the server key', async () => {
    const sealed = await sealWithKey('Harbour-View-2026', KEY);
    expect(sealed).not.toContain('Harbour');
    expect(sealed).toBe(await sealWithKey('Harbour-View-2026', KEY));
    expect(sealed).not.toBe(await sealWithKey('Harbour-View-2026', 'z'.repeat(64)));
    expect(sealed.length).toBeLessThanOrEqual(72);
  });
  it('are refused, never stored unprotected, when the server key is missing', async () => {
    await expect(sealPassword('Harbour-View-2026', '')).rejects.toThrow(/cannot be set or checked/);
  });
  it('move to a new key: the previous key and an unprotected password are still recognised', async () => {
    expect(await olderForms('Harbour-View-2026', KEY)).toEqual([await sealWithKey('Harbour-View-2026', KEY), 'Harbour-View-2026']);
    expect(await olderForms('Harbour-View-2026', '')).toEqual(['Harbour-View-2026']);
  });
  it('still refuses a password on the public breach list', async () => {
    // SHA-1 of "password" is 5BAA6 1E4C9B93F3F0682250B6CF8331B7EE68FD8
    const list = async () => new Response('1E4C9B93F3F0682250B6CF8331B7EE68FD8:52256179\r\nAAAA:0');
    expect(await isBreachedPassword('password', list as typeof fetch)).toBe(true);
    expect(await isBreachedPassword('Harbour-View-2026', list as typeof fetch)).toBe(false);
  });
});

describe('the connection a request came from', () => {
  it('is never taken from a value the caller can write', () => {
    expect(callerAddress(new Headers({ 'cf-connecting-ip': '203.0.113.9', 'x-forwarded-for': '1.1.1.1' }))).toBe('203.0.113.9');
    expect(callerAddress(new Headers({ 'x-forwarded-for': '1.1.1.1, 203.0.113.9' }))).toBe('203.0.113.9');
  });
  it('counts one IPv6 network as one connection and is stored only as a code', async () => {
    expect(networkOf('2001:db8:1:2:aaaa::1')).toBe(networkOf('2001:db8:1:2:bbbb::9'));
    const key = await sourceKey('203.0.113.9', KEY);
    expect(key).toMatch(/^[0-9a-f]{32}$/);
    expect(await sourceKey('203.0.113.9', '')).toBe('');
  });
});

describe('who may learn that an address has an account', () => {
  const admin = (rows: unknown, error: unknown = null) => {
    const q: Record<string, unknown> = {};
    for (const m of ['select', 'eq', 'not', 'gte', 'order']) q[m] = () => q;
    q.limit = () => Promise.resolve({ data: rows, error });
    return { from: () => q };
  };
  it('only the browser that verified the address', async () => {
    expect(await ownsAddress(admin([{ client_binding_hash: 'mine' }]), 'a@b.org', 'mine')).toBe(true);
    expect(await ownsAddress(admin([{ client_binding_hash: 'mine' }]), 'a@b.org', 'other')).toBe(false);
    expect(await ownsAddress(admin([]), 'a@b.org', 'mine')).toBe(false);
    expect(await ownsAddress(admin(null, { message: 'down' }), 'a@b.org', 'mine')).toBe(false);
  });
});
