import { secondFactorRefusal } from "../_shared/secondFactorGate.ts";
// Password sign-in with account lockout (owner decision, 23 Dec 2026).
//
// Every password check the app makes goes through here:
// - five wrong passwords in a row within 15 minutes lock the address for 15 minutes;
// - attempts during a lock are refused and logged, and never extend it;
// - a correct password while not locked clears the count;
// - the answer is the same for an unknown address, so nothing reveals whether an account exists.
// The counting, the lock and the audit entries live in the database routines
// (auth_lockout_*), which only this trusted server call may run.
// The password is never logged, stored or returned.
import { createClient } from 'npm:@supabase/supabase-js@2';
import { z } from 'npm:zod@3';
import { buildCorsHeaders, handleCorsPreflight } from '../_shared/cors.ts';
import { markPublicFunction } from '../_shared/publicFunction.ts';

markPublicFunction('Password sign-in: the caller has no session yet; lockout and uniform answers protect it');

const BodySchema = z.object({
  email: z.string().trim().min(3).max(320).email(),
  password: z.string().min(1).max(200),
  verify_only: z.boolean().optional(),
}).strict();

const INVALID = 'Invalid email or password.';
const LOCKED = 'Too many unsuccessful sign-in attempts. Please try again in 15 minutes, or reset your password.';

Deno.serve(async (req) => {
  { const __sfRefusal = await secondFactorRefusal(req); if (__sfRefusal) return __sfRefusal; }
  const preflight = handleCorsPreflight(req);
  if (preflight) return preflight;
  const cors = buildCorsHeaders(req);
  const json = (body: unknown, status = 200) =>
    new Response(JSON.stringify(body), { status, headers: { ...cors, 'Content-Type': 'application/json' } });

  if (req.method !== 'POST') return json({ ok: false, code: 'method_not_allowed' }, 405);

  let raw: unknown;
  try { raw = await req.json(); } catch { return json({ ok: false, code: 'invalid_request', message: INVALID }, 400); }
  const parsed = BodySchema.safeParse(raw);
  // A malformed address or empty password gets the same answer as a wrong password.
  if (!parsed.success) return json({ ok: false, code: 'invalid_credentials', message: INVALID }, 200);
  const { email, password, verify_only } = parsed.data;

  const url = Deno.env.get('SUPABASE_URL')!;
  const anonKey = Deno.env.get('SUPABASE_ANON_KEY') ?? Deno.env.get('SUPABASE_PUBLISHABLE_KEY') ?? '';
  const admin = createClient(url, Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!, { auth: { persistSession: false } });
  const ip = req.headers.get('x-forwarded-for') ?? req.headers.get('cf-connecting-ip') ?? null;
  const ua = req.headers.get('user-agent') ?? null;

  // 1. Locked? Refuse before the password is looked at; the attempt is logged, the lock is not extended.
  const { data: status, error: statusErr } = await admin.rpc('auth_lockout_status', { _email: email });
  if (statusErr) return json({ ok: false, code: 'sign_in_unavailable', message: 'Sign-in is temporarily unavailable. Please try again shortly.' }, 503);
  if ((status as { locked?: boolean } | null)?.locked) {
    await admin.rpc('auth_lockout_record_failure', { _email: email, _ip: ip, _ua: ua });
    return json({ ok: false, code: 'locked', message: LOCKED }, 200);
  }

  // 2. Check the password with the sign-in service, exactly as the browser did before.
  let res: Response;
  try {
    res = await fetch(`${url}/auth/v1/token?grant_type=password`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json', apikey: anonKey, Authorization: `Bearer ${anonKey}` },
      body: JSON.stringify({ email, password }),
    });
  } catch {
    return json({ ok: false, code: 'sign_in_unavailable', message: 'Sign-in is temporarily unavailable. Please try again shortly.' }, 503);
  }
  let body: Record<string, unknown> = {};
  try { body = await res.json(); } catch { /* unreadable body */ }

  if (res.ok && typeof body.access_token === 'string') {
    await admin.rpc('auth_lockout_record_success', { _email: email });
    if (verify_only) {
      // The caller only needed the password confirmed: end the session just created.
      try {
        await fetch(`${url}/auth/v1/logout?scope=local`, {
          method: 'POST', headers: { apikey: anonKey, Authorization: `Bearer ${body.access_token}` },
        });
      } catch { /* the short-lived session expires on its own */ }
      return json({ ok: true, verified: true }, 200);
    }
    return json({ ok: true, access_token: body.access_token, refresh_token: body.refresh_token }, 200);
  }

  const errorCode = typeof body.error_code === 'string' ? body.error_code : '';
  const upstream = typeof body.msg === 'string' ? body.msg
    : typeof body.error_description === 'string' ? body.error_description
    : typeof body.message === 'string' ? body.message : '';

  // 3. A wrong password (or unknown address) counts towards the lock.
  if (res.status === 400 && (errorCode === 'invalid_credentials' || /invalid login credentials/i.test(upstream))) {
    const { data: after } = await admin.rpc('auth_lockout_record_failure', { _email: email, _ip: ip, _ua: ua });
    if ((after as { locked?: boolean } | null)?.locked) return json({ ok: false, code: 'locked', message: LOCKED }, 200);
    return json({ ok: false, code: 'invalid_credentials', message: INVALID }, 200);
  }

  // 4. Anything else (deactivated account, unconfirmed address, service rate limit) keeps the
  //    sign-in service's own answer; the screen words it as it always has.
  return json({ ok: false, code: 'refused', upstream_status: res.status, upstream_message: upstream }, 200);
});
