// Sign-in address replacement for a managed account. The new address replaces the old one
// on the same account, so the old address stops working for sign-in.
export type EmailChangeDecision =
  | { ok: true; email: string }
  | { ok: false; code: 'INVALID_EMAIL' | 'UNCHANGED' | 'QA_BOUNDARY'; error: string };

const EMAIL_PATTERN = /^[^\s@]+@[^\s@]+\.[^\s@]{2,}$/;

export function emailChangeDecision(
  current: string | null | undefined,
  requested: unknown,
  isQa: (email: unknown) => boolean,
): EmailChangeDecision {
  const email = String(requested ?? '').trim().toLowerCase();
  if (!email || email.length > 255 || !EMAIL_PATTERN.test(email)) {
    return { ok: false, code: 'INVALID_EMAIL', error: 'Enter a valid email address.' };
  }
  if (email === String(current ?? '').trim().toLowerCase()) {
    return { ok: false, code: 'UNCHANGED', error: 'This is already the account email.' };
  }
  // Test identities and real accounts never swap address kinds (see replace_qa_email).
  if (isQa(current) !== isQa(email)) {
    return { ok: false, code: 'QA_BOUNDARY', error: 'This email address cannot be used for this account.' };
  }
  return { ok: true, email };
}
