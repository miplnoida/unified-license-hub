/**
 * Role sent with a public sign-up. A visitor can only ever register as an
 * applicant or a pre-licence registrant; staff and institution roles are
 * provisioned by administrators on the server. The server enforces the same
 * rule — this only keeps the browser from asking for anything else.
 */
export type PublicSignupRole = "applicant" | "pre_licensee";

export function publicSignupRole(requested?: string | null): PublicSignupRole {
  return requested === "applicant" ? "applicant" : "pre_licensee";
}
