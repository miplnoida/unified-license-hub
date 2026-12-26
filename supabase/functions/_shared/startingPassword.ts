import { isQaEmail } from "./qa-suppression.ts";

/** A password nobody sees; the account holder sets their own through a one-time link. */
export function unknowablePassword(): string {
  const bytes = crypto.getRandomValues(new Uint8Array(32));
  return Array.from(bytes, (b) => b.toString(16).padStart(2, "0")).join("") + "Aa1!";
}

/**
 * Staff never know a working password for someone else's account. Only a test address on a reserved
 * domain, which can never receive a link, keeps the temporary password typed by staff.
 */
export function keepsStaffPassword(email: unknown): boolean {
  return isQaEmail(email) && /@(qa\.olras\.invalid|example\.com)$/i.test(String(email).trim());
}
