/**
 * Telephone and password rules for registration answers.
 * The telephone box has no country selector, so the length follows the
 * international limit (7–15 digits); a number written with the +1 code must
 * have exactly ten digits after it.
 */
export const PHONE_MAX_DIGITS = 15;
export const PHONE_MIN_DIGITS = 7;

/** Drops anything that cannot be part of a telephone number as it is typed. */
export function sanitizePhoneInput(raw: string): string {
  let out = '';
  let digits = 0;
  for (const ch of String(raw ?? '')) {
    if (ch >= '0' && ch <= '9') {
      if (digits >= PHONE_MAX_DIGITS) continue;
      digits += 1;
      out += ch;
    } else if (ch === '+') {
      if (out.length === 0) out += ch;
    } else if (ch === ' ' || ch === '-' || ch === '(' || ch === ')') {
      out += ch;
    }
  }
  return out;
}

/** Error text for a telephone number, or null. An empty value is not judged here. */
export function phoneError(value: unknown): string | null {
  const text = String(value ?? '').trim();
  if (!text) return null;
  if (!/^\+?[\d\s\-()]+$/.test(text)) return 'Telephone may contain only digits, spaces, hyphens, brackets and a leading +';
  const digits = text.replace(/\D/g, '');
  if (text.startsWith('+1')) {
    return digits.length === 11 ? null : 'A +1 telephone number must have 10 digits after the country code';
  }
  if (digits.length < PHONE_MIN_DIGITS) return `Telephone must have at least ${PHONE_MIN_DIGITS} digits`;
  if (digits.length > PHONE_MAX_DIGITS) return `Telephone must have at most ${PHONE_MAX_DIGITS} digits`;
  return null;
}

export const PASSWORD_RULES = [
  { label: 'At least 8 characters', test: (p: string) => p.length >= 8 },
  { label: 'Uppercase letter', test: (p: string) => /[A-Z]/.test(p) },
  { label: 'Lowercase letter', test: (p: string) => /[a-z]/.test(p) },
  { label: 'Number', test: (p: string) => /\d/.test(p) },
  { label: 'Special character (!@#$...)', test: (p: string) => /[!@#$%^&*()_+\-=[\]{};':"\\|,.<>/?]/.test(p) },
];

/** Error text for a new password that misses a rule, or null. An empty value is not judged here. */
export function passwordError(value: unknown): string | null {
  const text = String(value ?? '');
  if (!text) return null;
  if (PASSWORD_RULES.every((r) => r.test(text))) return null;
  return 'Password must have at least 8 characters, with an uppercase letter, a lowercase letter, a number and a special character';
}
