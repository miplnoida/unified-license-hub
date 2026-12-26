import { describe, it, expect, vi, afterEach } from 'vitest';
import { classifyBearer, decideFromAnswer, secondFactorRefusal } from '../../supabase/functions/_shared/secondFactorGate';

const b64 = (o: unknown) => Buffer.from(JSON.stringify(o)).toString('base64').replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
const token = (claims: unknown) => `${b64({ alg: 'HS256' })}.${b64(claims)}.sig`;

describe('second sign-in gate for backend functions', () => {
  afterEach(() => vi.unstubAllGlobals());
  it('blocks protected work while permitting only the independently checked password completion operation', async () => {
    vi.stubGlobal('Deno', { env: { get: (name: string) => name === 'SUPABASE_URL' ? 'https://service.invalid' : 'publishable' } });
    const fetcher = vi.fn(async (url: string) => new Response(JSON.stringify(url.endsWith('/password_change_session_allowed')), { status: 200 }));
    vi.stubGlobal('fetch', fetcher);
    const req = new Request('https://app.invalid/function', { headers: { Authorization: `Bearer ${token({ sub: 'u1', role: 'authenticated', amr: [{ method: 'password' }] })}` } });
    expect((await secondFactorRefusal(req))?.status).toBe(403);
    expect(await secondFactorRefusal(req, 'password_completion')).toBeNull();
    expect(fetcher.mock.calls.map(([url]) => url)).toEqual([
      'https://service.invalid/rest/v1/rpc/second_factor_satisfied',
      'https://service.invalid/rest/v1/rpc/password_change_session_allowed',
    ]);
  });
  it('the completion exception still fails closed when its session check is refused', async () => {
    vi.stubGlobal('Deno', { env: { get: (name: string) => name === 'SUPABASE_URL' ? 'https://service.invalid' : 'publishable' } });
    vi.stubGlobal('fetch', vi.fn(async () => new Response('false', { status: 200 })));
    const req = new Request('https://app.invalid/function', { headers: { Authorization: `Bearer ${token({ sub: 'u1', role: 'authenticated' })}` } });
    expect((await secondFactorRefusal(req, 'password_completion'))?.status).toBe(403);
  });
  it('refuses recovery-only tokens before any full-rights function can run', async () => {
    const response = await secondFactorRefusal(new Request('https://app.invalid/function', {
      headers: { Authorization: `Bearer ${token({ sub: 'u1', role: 'authenticated', amr: [{ method: 'recovery' }] })}` },
    }));
    expect(response?.status).toBe(403);
    expect(await response?.json()).toMatchObject({ code: 'PASSWORD_RECOVERY_ONLY' });
  });
  it('treats a token naming a user as a user session, whatever role it claims to hold', () => {
    expect(classifyBearer(`Bearer ${token({ sub: 'u1', role: 'authenticated' })}`)).toBe('user');
    expect(classifyBearer(`Bearer ${token({ sub: 'u1' })}`)).toBe('user');
    expect(classifyBearer(`bearer ${token({ sub: 'u1', role: 'super_admin' })}`)).toBe('user');
  });

  it('leaves signed-out, publishable-key and backend callers to the function own authorization', () => {
    expect(classifyBearer(null)).toBe('none');
    expect(classifyBearer('')).toBe('none');
    expect(classifyBearer('Bearer sb_publishable_abc')).toBe('none');
    expect(classifyBearer(`Bearer ${token({ role: 'anon' })}`)).toBe('none');
    expect(classifyBearer(`Bearer ${token({ role: 'service_role' })}`)).toBe('none');
    expect(classifyBearer('Bearer a.b.c')).toBe('none');
  });

  it('allows only a literal true answer from the database', () => {
    expect(decideFromAnswer(200, true)).toBe('allow');
    expect(decideFromAnswer(200, false)).toBe('second_factor_required');
    expect(decideFromAnswer(200, 'true')).toBe('second_factor_required');
    expect(decideFromAnswer(200, null)).toBe('second_factor_required');
    expect(decideFromAnswer(403, { message: 'SECOND_FACTOR_REQUIRED' })).toBe('second_factor_required');
  });

  it('refuses when the caller cannot be identified or the check cannot be made', () => {
    expect(decideFromAnswer(401, null)).toBe('unauthenticated');
    expect(decideFromAnswer(500, null)).toBe('unavailable');
    expect(decideFromAnswer(503, true)).toBe('unavailable');
  });
});
