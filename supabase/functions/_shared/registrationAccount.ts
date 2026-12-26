// Who may be told that an email address already has an account: only the person who has just
// proved, in this browser, that they can read that address's mailbox.
import { bindingAccepts } from "./registrationBinding.ts";

export const EXISTING_ACCOUNT_CODE = "EXISTING_ACCOUNT";
export const existingAccountAnswer = () => ({
  error: "You already have an account with this email address. Sign in, or reset your password if you have forgotten it.",
  code: EXISTING_ACCOUNT_CODE,
});

/** A registration code for this address was verified in the last 24 hours by the browser presenting `presentedBinding`. */
// deno-lint-ignore no-explicit-any
export async function ownsAddress(admin: any, email: string, presentedBinding: string | null): Promise<boolean> {
  const { data, error } = await admin.from("otp_verifications").select("id, client_binding_hash")
    .eq("user_email", email).eq("channel", "email").eq("purpose", "registration").not("verified_at", "is", null)
    .gte("verified_at", new Date(Date.now() - 24 * 60 * 60 * 1000).toISOString())
    .order("created_at", { ascending: false }).limit(10);
  if (error) return false;
  return ((data ?? []) as Array<{ client_binding_hash?: string | null }>).some((r) => bindingAccepts(r.client_binding_hash, presentedBinding));
}
