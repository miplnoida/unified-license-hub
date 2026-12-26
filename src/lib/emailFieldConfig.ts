/**
 * Admin-configurable behaviour for dynamic `email` fields, shared by every form
 * builder (registration, pre-licensee, post-licensee, returns, internal forms).
 *
 * Backward compatibility: both flags are optional and default to OFF, so email
 * fields saved before this feature keep behaving exactly as they did — no form
 * suddenly starts demanding verification or uniqueness.
 */

import { EMAIL_FORMAT, isValidEmailFormat } from './registrationFieldLimits';

export interface EmailFieldSettings {
  /** Applicant must complete OTP verification of this address. */
  requireVerification: boolean;
  /** Address must not already belong to another account/registration. */
  requireUniqueness: boolean;
}

export const EMAIL_FIELD_SETTINGS_OFF: EmailFieldSettings = {
  requireVerification: false,
  requireUniqueness: false,
};

interface EmailFieldLike {
  type?: string;
  validation?: {
    requireEmailVerification?: boolean;
    uniqueEmail?: boolean;
  } | null;
}

/** Resolve the two settings for a field. Non-email fields always return OFF. */
export function resolveEmailFieldSettings(field?: EmailFieldLike | null): EmailFieldSettings {
  if (!field || field.type !== 'email') return EMAIL_FIELD_SETTINGS_OFF;
  const v = field.validation || {};
  return {
    requireVerification: v.requireEmailVerification === true,
    requireUniqueness: v.uniqueEmail === true,
  };
}

export function hasEmailFieldSettings(field?: EmailFieldLike | null): boolean {
  const s = resolveEmailFieldSettings(field);
  return s.requireVerification || s.requireUniqueness;
}

export const EMAIL_NOT_VERIFIED_MESSAGE = 'Please verify this email address to continue.';
/** Shown only after the person has verified the address, so it tells nobody else that an account exists. */
export const EMAIL_ALREADY_IN_USE_MESSAGE =
  'You already have an account with this email address. Sign in, or reset your password if you have forgotten it.';
export const EMAIL_UNIQUENESS_CHECKING_MESSAGE = 'Checking email availability…';

/**
 * True when the form's own error under the field already tells the applicant
 * what the control's availability line would say. The control then stays
 * silent, so the same refusal is never printed twice under one email box.
 */
export function emailStatusRepeatsFormError(
  unique: 'idle' | 'checking' | 'available' | 'taken',
  formError?: string | null,
): boolean {
  const shown = (formError || '').trim();
  if (!shown) return false;
  if (unique === 'taken') return /already (in use|registered|have an account)/i.test(shown);
  if (unique === 'checking') return shown === EMAIL_UNIQUENESS_CHECKING_MESSAGE;
  return false;
}

export const EMAIL_PATTERN = EMAIL_FORMAT;

export function isValidEmailValue(value: unknown): boolean {
  return isValidEmailFormat(value);
}
