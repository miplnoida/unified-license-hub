import { secondFactorRefusal } from "../_shared/secondFactorGate.ts";
// Completes a password change for the signed-in caller and, only after the
// password route confirms success, clears profiles.force_password_change.
//
// Security contract (S1a, DEF-E4-08):
// - The target is always the validated caller; the request carries no user id.
// - The password is changed through the standard user password route with the
//   caller's own session token (not the administration route), so the existing
//   complexity, reauthentication and session rules apply unchanged.
// - Inactive or blocked accounts are refused before anything changes.
// - The password is never logged, stored or returned.
// - Sends no email and queues no notification.
import { createClient } from 'npm:@supabase/supabase-js@2';
import { z } from 'npm:zod@3';
import { buildCorsHeaders, handleCorsPreflight } from '../_shared/cors.ts';
import { logComplianceAudit } from '../_shared/audit.ts';
import { isBreachedPassword, KNOWN_WEAK_PASSWORD, sealPassword } from '../_shared/passwordSeal.ts';
import { isPasswordLinkToken, passwordChangeRequirement } from '../_shared/passwordChangeAuthority.ts';

const BodySchema = z.object({ new_password: z.string().min(8).max(72), current_password: z.string().min(1).max(200).optional() }).strict();

Deno.serve(async (req) => {
  const preflight = handleCorsPreflight(req);
  if (preflight) return preflight;
  const cors = buildCorsHeaders(req);
  const json = (body: unknown, status = 200) =>
    new Response(JSON.stringify(body), { status, headers: { ...cors, 'Content-Type': 'application/json' } });

  if (req.method !== 'POST') return json({ ok: false, code: 'method_not_allowed' }, 405);

  const authHeader = req.headers.get('Authorization') || '';
  if (!authHeader.startsWith('Bearer ')) return json({ ok: false, code: 'unauthorized' }, 401);
  const token = authHeader.slice('Bearer '.length).trim();

  const url = Deno.env.get('SUPABASE_URL')!;
  const anonKey = Deno.env.get('SUPABASE_ANON_KEY') ?? Deno.env.get('SUPABASE_PUBLISHABLE_KEY') ?? '';
  const admin = createClient(url, Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!, { auth: { persistSession: false } });

  // 1. Validate the session with the sign-in service; the caller is the only possible target.
  const { data: userData, error: userErr } = await admin.auth.getUser(token);
  const caller = userData?.user;
  if (userErr || !caller?.id) return json({ ok: false, code: 'unauthorized' }, 401);
  const uid = caller.id;
  // Only this narrow password-setting operation accepts a verified link without the login code.
  // The bearer is validated above; a caller-supplied recovery flag is never consulted.
  if (!isPasswordLinkToken(token)) {
    const secondFactor = await secondFactorRefusal(req, 'password_completion');
    if (secondFactor) return secondFactor;
  }

  // 2. Refuse blocked or inactive accounts.
  const { data: authRow, error: authRowErr } = await admin.auth.admin.getUserById(uid);
  if (authRowErr || !authRow?.user) return json({ ok: false, code: 'unauthorized' }, 401);
  const bannedUntil = (authRow.user as { banned_until?: string | null }).banned_until;
  if (bannedUntil && new Date(bannedUntil).getTime() > Date.now()) return json({ ok: false, code: 'account_blocked' }, 403);

  const { data: profile, error: profileErr } = await admin
    .from('profiles').select('id, status, force_password_change').eq('id', uid).maybeSingle();
  if (profileErr) return json({ ok: false, code: 'profile_unavailable' }, 503);
  // Applicants have no staff or institution profile; their own record is the applicant account.
  if (!profile) {
    const { data: applicant, error: applicantErr } = await admin.from('pre_license_users').select('id').eq('id', uid).maybeSingle();
    if (applicantErr) return json({ ok: false, code: 'profile_unavailable' }, 503);
    if (!applicant) return json({ ok: false, code: 'profile_not_found' }, 403);
  }
  if (profile && profile.status !== 'active') return json({ ok: false, code: 'account_inactive' }, 403);

  // 3. Validate input.
  let raw: unknown;
  try { raw = await req.json(); } catch { return json({ ok: false, code: 'invalid_body' }, 400); }
  const parsed = BodySchema.safeParse(raw);
  if (!parsed.success) return json({ ok: false, code: 'invalid_password', message: 'Password must be 8 to 72 characters.' }, 400);
  if (!/\S/u.test(parsed.data.new_password)) return json({ ok: false, code: 'password_rejected', message: 'Password cannot contain only spaces. Enter a password with non-space characters.' }, 400);

  const requirement = passwordChangeRequirement(token, parsed.data.current_password, profile?.force_password_change === true);
  if (requirement === 'missing') return json({ ok: false, code: 'current_password_required', message: 'Current Password is required.' }, 400);
  // Reauthenticate here, not in the browser: a stolen ordinary session cannot skip this check.
  // Use the existing guarded sign-in path, preserving its connection limits and account lockout.
  if (requirement === 'verify') {
    let checked: { ok?: boolean; verified?: boolean; message?: string };
    try {
      const response = await fetch(`${url}/functions/v1/secure-sign-in`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json', apikey: anonKey, Authorization: authHeader },
        body: JSON.stringify({ email: caller.email, password: parsed.data.current_password, verify_only: true }),
      });
      checked = await response.json();
      if (!response.ok) return json({ ok: false, code: 'reauthentication_unavailable', message: 'Unable to verify your current password. Please try again.' }, 503);
    } catch {
      return json({ ok: false, code: 'reauthentication_unavailable', message: 'Unable to verify your current password. Please try again.' }, 503);
    }
    if (!checked.ok || !checked.verified) return json({ ok: false, code: 'current_password_rejected', message: checked.message || 'Current password is incorrect.' }, 400);
  }

  if (await isBreachedPassword(parsed.data.new_password)) {
    return json({ ok: false, code: 'password_rejected', error_code: 'weak_password', message: KNOWN_WEAK_PASSWORD }, 400);
  }

  let sealed: string;
  try { sealed = await sealPassword(parsed.data.new_password); } catch (e) {
    console.error('complete-password-change', (e as Error).message);
    return json({ ok: false, code: 'password_service_unavailable' }, 503);
  }

  // 4. Change the password as the caller, through the standard route.
  let pwRes: Response;
  try {
    pwRes = await fetch(`${url}/auth/v1/user`, {
      method: 'PUT',
      headers: { 'Content-Type': 'application/json', apikey: anonKey, Authorization: `Bearer ${token}` },
      body: JSON.stringify({ password: sealed, ...(requirement === 'verify' ? { current_password: await sealPassword(parsed.data.current_password!) } : {}) }),
    });
  } catch {
    return json({ ok: false, code: 'password_service_unavailable' }, 503);
  }
  if (!pwRes.ok) {
    let msg = 'The password could not be changed.';
    let errCode: string | undefined;
    try {
      const b = await pwRes.json();
      if (typeof b?.msg === 'string') msg = b.msg; else if (typeof b?.message === 'string') msg = b.message;
      if (typeof b?.error_code === 'string') errCode = b.error_code;
    } catch { /* body not readable */ }
    return json({ ok: false, code: 'password_rejected', error_code: errCode, message: msg }, pwRes.status === 401 ? 401 : 400);
  }
  await pwRes.body?.cancel();

  // 5. Only now clear the requirement; retry, and stay on the safe side if it fails.
  let cleared = !profile;
  for (let attempt = 0; attempt < 3 && !cleared; attempt++) {
    const { error } = await admin.from('profiles')
      .update({ force_password_change: false, updated_at: new Date().toISOString() }).eq('id', uid);
    cleared = !error;
  }

  // A reset from a verified link ends any sign-in lock, now that the new password is really saved.
  if (requirement === 'recovery') {
    const { error } = await admin.rpc('auth_lockout_clear_after_password_saved', { _user_id: uid });
    if (error) console.error('complete-password-change: lock not cleared', error.message);
  }

  await logComplianceAudit(admin, {
    actorId: uid,
    actionType: 'UPDATE',
    objectType: 'profile_password_change',
    objectId: uid,
    afterValue: { password_changed: true, requirement_cleared: cleared, was_required: !!profile?.force_password_change },
    metadata: { function: 'complete-password-change' },
  });

  if (!cleared) return json({ ok: false, code: 'requirement_not_cleared', password_changed: true }, 200);
  return json({ ok: true, password_changed: true }, 200);
});
