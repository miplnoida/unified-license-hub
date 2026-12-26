import { secondFactorRefusal } from "../_shared/secondFactorGate.ts";
// Creates the sign-in account for the registration journeys that need one first.
// The sign-in service's own public sign-up is not used: it answers differently for a known address
// and would accept an address nobody has verified. Here the address must have been verified by code
// in the same browser, so only its owner ever learns that it already has an account.
import { createClient } from 'npm:@supabase/supabase-js@2';
import { z } from 'npm:zod@3';
import { buildCorsHeaders, handleCorsPreflight } from '../_shared/cors.ts';
import { markPublicFunction } from '../_shared/publicFunction.ts';
import { bindingHash } from '../_shared/registrationBinding.ts';
import { existingAccountAnswer, ownsAddress } from '../_shared/registrationAccount.ts';
import { isBreachedPassword, KNOWN_WEAK_PASSWORD, sealedOrPlain } from '../_shared/passwordSeal.ts';
import { withinPublicLimit } from '../_shared/requestSource.ts';

markPublicFunction('Applicant account creation: the caller has no account yet; email verification by code is required');

const BodySchema = z.object({
  email: z.string().trim().toLowerCase().email().max(254),
  password: z.string().min(8).max(72),
  full_name: z.string().trim().min(2).max(200),
  client_binding: z.string().max(128),
}).strict();

Deno.serve(async (req) => {
  { const __sfRefusal = await secondFactorRefusal(req); if (__sfRefusal) return __sfRefusal; }
  const preflight = handleCorsPreflight(req);
  if (preflight) return preflight;
  const json = (body: unknown, status = 200) =>
    new Response(JSON.stringify(body), { status, headers: { ...buildCorsHeaders(req), 'Content-Type': 'application/json' } });
  if (req.method !== 'POST') return json({ error: 'Not available' }, 405);

  const parsed = BodySchema.safeParse(await req.json().catch(() => null));
  if (!parsed.success) return json({ error: 'Check your name, email address and password, then try again.', fields: parsed.error.flatten().fieldErrors }, 400);
  const { email, password, full_name, client_binding } = parsed.data;

  const admin = createClient(Deno.env.get('SUPABASE_URL')!, Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!, { auth: { persistSession: false } });
  if (!(await withinPublicLimit(admin, req, 'registration', 30))) {
    return json({ error: 'Too many registrations were sent from this connection. Please try again in an hour.', code: 'TRY_LATER' });
  }
  if (!(await ownsAddress(admin, email, await bindingHash(client_binding)))) {
    return json({ error: 'Verify your email address before creating the account.', code: 'EMAIL_NOT_VERIFIED' });
  }
  const { data: exists, error: existsError } = await admin.rpc('check_primary_user_email_exists', { p_email: email });
  if (existsError) return json({ error: 'The account could not be created right now. Please try again.', code: 'TRY_LATER' });
  if (exists === true) return json(existingAccountAnswer());
  if (await isBreachedPassword(password)) return json({ error: KNOWN_WEAK_PASSWORD, code: 'weak_password' });

  const { error } = await admin.auth.admin.createUser({
    email, password: await sealedOrPlain(password), email_confirm: true, user_metadata: { full_name, role: 'pre_licensee' },
  });
  if (error) {
    console.error('create-applicant-account', error.message);
    return json(/already|exists/i.test(error.message) ? existingAccountAnswer() : { error: 'The account could not be created. Please try again.', code: 'ACCOUNT_CREATE_FAILED' });
  }
  return json({ ok: true });
});
