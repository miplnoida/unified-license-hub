/**
 * Character limits for typed answers in registration and application forms.
 * The limit follows what the field holds (post code, name, address …). The
 * form designer can set a shorter limit on any field, and any limit on a
 * long-text box; a single-line box never exceeds its ceiling.
 */
import { z } from 'zod';
import { parse } from 'tldts';
import { EMAIL_ADDRESS_PATTERN, publicEmailFormat } from '../../supabase/functions/_shared/emailAddressFormat';

type LimitField = {
  type?: string;
  label?: string;
  fieldName?: string;
  validation?: { maxLength?: number } | null;
};

export const REGISTRATION_LIMITS = {
  postCode: 12,
  phone: 20,
  identifier: 50,
  email: 100,
  password: 72,
  name: 100,
  address: 100,
  text: 100,
  textarea: 1000,
  numberDigits: 15,
} as const;

const POST_CODE = /(post\s*code|postal|zip)/i;
const POST_CODE_FORMAT = /^[A-Za-z0-9][A-Za-z0-9 -]*$/;

export function isPostCodeField(field: LimitField): boolean {
  return POST_CODE.test(`${field.label || ''} ${field.fieldName || ''}`.replace(/_/g, ' '));
}

export function registrationMaxLength(field: LimitField): number {
  const configured = field.validation?.maxLength;
  const hasConfigured = typeof configured === 'number' && configured > 0;
  // A long-text box follows the designer's limit as set. A single-line box
  // follows it only up to the ceiling for what the box holds.
  if (hasConfigured && field.type === 'textarea') return configured as number;
  if (hasConfigured) return Math.min(configured as number, defaultMaxLength(field));
  return defaultMaxLength(field);
}

function defaultMaxLength(field: LimitField): number {
  const name = `${field.label || ''} ${field.fieldName || ''}`.replace(/_/g, ' ').toLowerCase();
  if (field.type === 'textarea') return REGISTRATION_LIMITS.textarea;
  if (field.type === 'password' || field.type === 'confirm_password' || name.includes('password')) return REGISTRATION_LIMITS.password;
  if (field.type === 'email' || name.includes('email')) return REGISTRATION_LIMITS.email;
  if (field.type === 'phone') return REGISTRATION_LIMITS.phone;
  if (isPostCodeField(field)) return REGISTRATION_LIMITS.postCode;
  if (/(street|address|room|suite)/.test(name)) return REGISTRATION_LIMITS.address;
  if (/\b(number|no\.?|code|tin|id)\b/.test(name)) return REGISTRATION_LIMITS.identifier;
  return REGISTRATION_LIMITS.text;
}

/** Error text for a typed answer that breaks its limit or format, or null. */
export function registrationTextError(field: LimitField, value: unknown): string | null {
  if (value === null || value === undefined || typeof value === 'object') return null;
  const text = String(value);
  if (!text) return null;
  const max = registrationMaxLength(field);
  if (text.length > max) return `Maximum ${max} characters`;
  if (isPostCodeField(field) && !POST_CODE_FORMAT.test(text.trim())) {
    return 'Post code may contain only letters, numbers, spaces and hyphens';
  }
  return null;
}

// Each domain label must start/end with a letter or digit, and cannot
// exceed DNS's 63-character label limit. A format check is not proof of
// domain existence or mailbox ownership; OTP verification remains separate.
export const EMAIL_FORMAT = EMAIL_ADDRESS_PATTERN;
const emailSchema = z.string().trim().max(REGISTRATION_LIMITS.email).regex(EMAIL_FORMAT)
  .refine(value => publicEmailFormat(value, domain => parse(domain, { allowPrivateDomains: true }), true));

export function isValidEmailFormat(value: unknown): boolean {
  return emailSchema.safeParse(value).success;
}

/**
 * Message shown under a field while the applicant is still on the step:
 * the limit was reached, or (once they leave the field) the email is not valid.
 */
export function registrationTypingNote(field: LimitField, value: unknown, leftField: boolean): string | null {
  if (value === null || value === undefined || typeof value === 'object') return null;
  const text = String(value);
  if (!text) return null;
  const isEmail = field.type === 'email';
  if (isEmail && leftField && !isValidEmailFormat(text)) {
    return 'Enter a valid email address, for example name@example.com';
  }
  const max = registrationMaxLength(field);
  if (text.length >= max) return `Maximum ${max} characters reached`;
  return null;
}
