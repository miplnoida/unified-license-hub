import { secondFactorRefusal } from "../_shared/secondFactorGate.ts";
// Password sign-in with account lockout (owner decisions, 23 and 26 Dec 2026).
//
// Every password check the app makes goes through here:
// - five wrong passwords in a row within 15 minutes lock the address for 15 minutes; attempts during
//   a lock are refused and logged, and never extend it;
// - a connection the person already signs in from has its own count, so a stranger's wrong passwords
//   never lock them out there;
// - one connection cannot try many accounts or keep locking the same one, and must pass the robot
//   check after three wrong passwords when that check is switched on;
// - the answer is the same for an unknown address, and only the connection that caused a lock is told
//   about it, so nothing reveals whether an account exists or is locked.
// The sign-in service holds a sealed password (_shared/passwordSeal.ts), so calling its public address
// directly with a person's password fails for sealed accounts. A session opened there anyway (an
// account not yet sealed) is not recorded in auth_app_sessions, so the database, file store and
// background services refuse it.
// The password is never logged, stored or returned.
import { createClient } from 'npm:@supabase/supabase-js@2';
import { z } from 'npm:zod@3';
import { buildCorsHeaders, handleCorsPreflight } from '../_shared/cors.ts';
import { markPublicFunction } from '../_shared/publicFunction.ts';
import { olderForms, sealPassword } from '../_shared/passwordSeal.ts';
import { callerAddress, sourceKey } from '../_shared/requestSource.ts';

markPublicFunction('Password sign-in: the caller has no session yet; lockout and uniform answers protect it');

const BodySchema = z.object({
  email: z.string().trim().min(3).max(320).email(),
  password: z.string().min(1).max(200),
  verify_only: z.boolean().optional(),
  captcha_verification_id: z.string().uuid().optional(),
}).strict();

const INVALID = 'Invalid email or password.';
const CHALLENGE = 'Please complete the security check, then sign in again.';
const UNAVAILABLE = 'Sign-in is temporarily unavailable. Please try again shortly.';
const LOCKED = 'Too many unsuccessful sign-in attempts. Please try again in 15 minutes, or reset your password.';

Deno.serve(async (req) => {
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
  const { email, password, verify_only, captcha_verification_id } = parsed.data;
  // Only password verification may use the limited completion check; it returns no session.
  const sessionRefusal = await secondFactorRefusal(req, verify_only ? 'password_completion' : 'protected');
  if (sessionRefusal) return sessionRefusal;

  const url = Deno.env.get('SUPABASE_URL')!;
  const anonKey = Deno.env.get('SUPABASE_ANON_KEY') ?? Deno.env.get('SUPABASE_PUBLISHABLE_KEY') ?? '';
  const admin = createClient(url, Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!, { auth: { persistSession: false } });
  const ip = callerAddress(req.headers);
  const source = await sourceKey(ip);
  const ua = req.headers.get('user-agent') ?? null;

  // Without the server key every password would look wrong and lock people out: refuse before counting.
  let sealed: string;
  try { sealed = await sealPassword(password); } catch (e) {
    console.error('secure-sign-in', (e as Error).message);
    return json({ ok: false, code: 'sign_in_unavailable', message: UNAVAILABLE }, 503);
  }

  // 1. Allowed to try? Decided before the password is looked at.
  const { data: status, error: statusErr } = await admin.rpc('auth_sign_in_status', { _email: email, _source: source });
  if (statusErr || !status) return json({ ok: false, code: 'sign_in_unavailable', message: UNAVAILABLE }, 503);
  const gate = status as { allowed?: boolean; show_lock?: boolean; challenge?: boolean };
  if (!gate.allowed) {
    await admin.rpc('auth_sign_in_failed', { _email: email, _source: source, _ip: ip, _ua: ua });
    return gate.show_lock ? json({ ok: false, code: 'locked', message: LOCKED }) : json({ ok: false, code: 'invalid_credentials', message: INVALID });
  }
  if (gate.challenge && !(await challengePassed(admin, captcha_verification_id))) {
    return json({ ok: false, code: 'challenge_required', message: CHALLENGE });
  }

  // 2. Check the password with the sign-in service: the sealed form first, then the form an account
  //    created before sealing still has.
  const check = (secret: string) => fetch(`${url}/auth/v1/token?grant_type=password`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json', apikey: anonKey, Authorization: `Bearer ${anonKey}` },
    body: JSON.stringify({ email, password: secret }),
  });
  let res: Response;
  let body: Record<string, unknown> = {};
  try {
    res = await check(sealed);
    body = await readBody(res);
    if (isWrongPassword(res, body)) {
      for (const form of await olderForms(password)) {
        const older = await check(form);
        const olderBody = await readBody(older);
        if (isWrongPassword(older, olderBody)) continue;
        res = older;
        body = olderBody;
        const uid = (olderBody.user as { id?: string } | undefined)?.id;
        // Convert at a real sign-in only: changing a password ends the account's sessions, so a
        // signed-in person confirming their password would otherwise be signed out while doing it.
        if (older.ok && uid && !verify_only) {
          const { error: sealErr } = await admin.auth.admin.updateUserById(uid, { password: sealed });
          if (sealErr) {
            // Do not hand over a legacy session when its conversion failed.
            try {
              await fetch(`${url}/auth/v1/logout?scope=local`, {
                method: 'POST', headers: { apikey: anonKey, Authorization: `Bearer ${olderBody.access_token}` },
              });
            } catch { /* refuse regardless of whether revocation is available */ }
            return json({ ok: false, code: 'sign_in_unavailable', message: UNAVAILABLE }, 503);
          }
          else {
            const again = await check(sealed);
            const againBody = await readBody(again);
            if (!again.ok) return json({ ok: false, code: 'sign_in_unavailable', message: UNAVAILABLE }, 503);
            res = again;
            body = againBody;
          }
        }
        break;
      }
    }
  } catch {
    return json({ ok: false, code: 'sign_in_unavailable', message: UNAVAILABLE }, 503);
  }

  if (res.ok && typeof body.access_token === 'string') {
    await admin.rpc('auth_sign_in_succeeded', { _email: email, _source: source });
    if (verify_only) {
      // The caller only needed the password confirmed: end the session just created.
      try {
        await fetch(`${url}/auth/v1/logout?scope=local`, {
          method: 'POST', headers: { apikey: anonKey, Authorization: `Bearer ${body.access_token}` },
        });
      } catch { /* the short-lived session expires on its own */ }
      return json({ ok: true, verified: true }, 200);
    }
    // Data, files and background services accept only sessions recorded here, so one opened at the
    // sign-in service directly, around these limits, reaches nothing.
    const { data: recorded, error: recordErr } = await admin.rpc('auth_app_session_record', {
      _session_id: sessionIdOf(body.access_token), _user_id: (body.user as { id?: string } | undefined)?.id ?? null,
    });
    if (recordErr || recorded !== true) {
      console.error('secure-sign-in: session not recorded', recordErr?.message ?? 'refused');
      return json({ ok: false, code: 'sign_in_unavailable', message: UNAVAILABLE }, 503);
    }
    return json({ ok: true, access_token: body.access_token, refresh_token: body.refresh_token }, 200);
  }

  // 3. A wrong password (or unknown address) counts towards the lock.
  if (isWrongPassword(res, body)) {
    const { data: after } = await admin.rpc('auth_sign_in_failed', { _email: email, _source: source, _ip: ip, _ua: ua });
    if ((after as { locked?: boolean } | null)?.locked) return json({ ok: false, code: 'locked', message: LOCKED }, 200);
    return json({ ok: false, code: 'invalid_credentials', message: INVALID }, 200);
  }

  const upstream = upstreamMessage(body);
  // 4. Anything else (deactivated account, unconfirmed address, service rate limit) keeps the
  //    sign-in service's own answer; the screen words it as it always has.
  return json({ ok: false, code: 'refused', upstream_status: res.status, upstream_message: upstream }, 200);
});

/** The session named in a token the sign-in service has just issued to this function. */
function sessionIdOf(accessToken: string): string | null {
  try {
    const part = accessToken.split('.')[1].replace(/-/g, '+').replace(/_/g, '/');
    const claims = JSON.parse(atob(part.padEnd(Math.ceil(part.length / 4) * 4, '=')));
    return typeof claims.session_id === 'string' ? claims.session_id : null;
  } catch { return null; }
}

async function readBody(res: Response): Promise<Record<string, unknown>> {
  try { return (await res.json()) ?? {}; } catch { return {}; }
}

function upstreamMessage(body: Record<string, unknown>): string {
  for (const v of [body.msg, body.error_description, body.message]) if (typeof v === 'string') return v;
  return '';
}

function isWrongPassword(res: Response, body: Record<string, unknown>): boolean {
  return res.status === 400 && (body.error_code === 'invalid_credentials' || /invalid login credentials/i.test(upstreamMessage(body)));
}

/** Nothing is asked while the robot check is switched off in Settings; otherwise a passed check is used up once. */
async function challengePassed(admin: ReturnType<typeof createClient>, verificationId: string | undefined): Promise<boolean> {
  const { data: setting, error } = await admin.from('site_settings').select('value').eq('key', 'captcha_enabled').maybeSingle();
  if (!error && setting?.value !== true && setting?.value !== 'true') return true;
  if (!verificationId) return false;
  const { data: used } = await admin.from('captcha_verifications').update({ consumed_at: new Date().toISOString() })
    .eq('id', verificationId).is('consumed_at', null).gt('expires_at', new Date().toISOString()).select('id');
  return !!used?.length;
}
