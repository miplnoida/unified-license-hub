// DEF-E4-56: who a bulk-intake row may be filed for.
// A row with no email, or the caller's own account, is filed under the caller.
// Naming anyone else is allowed only for a Super Administrator, or when the named person
// belongs to an institution the caller fully covers (all-regulators rule).
// Anything not positively covered is refused, and an unknown email gets the same answer as an
// out-of-scope one so the response does not reveal which accounts exist.
// Pure helper shared by the function and its test.

export interface NamedProfile {
  id: string;
  licensee_id?: string | null;
}

export type OnBehalfDecision =
  | { ok: true; applicantId: string }
  | { ok: false; error: string };

export function refusalMessage(email: string): string {
  return `You cannot file for '${email}': the address is unknown or the person's institution is outside your regulator assignments`;
}

export function onBehalfDecision(
  email: string,
  callerId: string,
  profile: NamedProfile | undefined,
  covered: ReadonlySet<string>,
  isSuperAdmin: boolean,
): OnBehalfDecision {
  if (!email) return { ok: true, applicantId: callerId };
  if (!profile) return { ok: false, error: refusalMessage(email) };
  if (profile.id === callerId || isSuperAdmin) return { ok: true, applicantId: profile.id };
  if (profile.licensee_id && covered.has(profile.licensee_id)) return { ok: true, applicantId: profile.id };
  return { ok: false, error: refusalMessage(email) };
}
