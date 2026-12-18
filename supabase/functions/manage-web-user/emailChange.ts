// Sign-in address replacement for a managed account. The new address replaces the old one
// on the same account, so the old address stops working for sign-in.
export type EmailChangeDecision =
  | { ok: true; email: string }
  | { ok: false; code: 'INVALID_EMAIL' | 'UNCHANGED' | 'QA_BOUNDARY'; error: string };

const EMAIL_PATTERN = /^[^\s@]+@[^\s@]+\.[^\s@]{2,}$/;

export interface PresentationEmailAuthority {
  userId: string;
  licenseeId: string | null;
  registeredQa: boolean;
  superAdmin: boolean;
}

// Owner-approved exact-account exception, never a domain-wide allow-list.
export function presentationEmailChangeAllowed(current: unknown, requested: unknown, authority?: PresentationEmailAuthority): boolean {
  if (!authority?.superAdmin || !authority.registeredQa ||
      authority.userId !== 'c4a8a2ff-e2d2-4b69-acde-9ba20be331ec' ||
      authority.licenseeId !== '5aad857e-894a-4aa2-890b-0796bb963e5a') return false;
  const from = String(current ?? '').trim().toLowerCase();
  const to = String(requested ?? '').trim().toLowerCase();
  const original = 'aisha.greenaway-cole@qa.olras.invalid';
  const replacement = 'aisha.greenaway-cole@yopmail.com';
  return (from === original && to === replacement) || (from === replacement && to === original);
}

export function emailChangeDecision(
  current: string | null | undefined,
  requested: unknown,
  isQa: (email: unknown) => boolean,
  authority?: PresentationEmailAuthority,
): EmailChangeDecision {
  const email = String(requested ?? '').trim().toLowerCase();
  if (!email || email.length > 255 || !EMAIL_PATTERN.test(email)) {
    return { ok: false, code: 'INVALID_EMAIL', error: 'Enter a valid email address.' };
  }
  if (email === String(current ?? '').trim().toLowerCase()) {
    return { ok: false, code: 'UNCHANGED', error: 'This is already the account email.' };
  }
  // Test identities and real accounts never swap address kinds (see replace_qa_email).
  if (isQa(current) !== isQa(email) && !presentationEmailChangeAllowed(current, email, authority)) {
    return { ok: false, code: 'QA_BOUNDARY', error: 'This email address cannot be used for this account.' };
  }
  return { ok: true, email };
}
