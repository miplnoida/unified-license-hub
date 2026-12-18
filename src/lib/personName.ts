/**
 * Name-of-a-person answers (authorised officer, signatory, director …).
 *
 * A field counts as a person's name when it is a single-line text box whose
 * label or field name identifies a personal name (Full/First/Last name or a
 * name together with a role only a person holds). This includes table columns.
 * Company or product names (legal name, branch name, shareholder, holder,
 * service provider …) are deliberately left out: they may contain digits and
 * punctuation.
 *
 * Screen check only: input restrictions plus Next / Submit validation;
 * saved answers are not rewritten.
 */
type NameField = { type?: string; label?: string; fieldName?: string };

const PERSON_ROLE = /\b(authori[sz]ed (officer|signatory|person|representative)|officer|signatory|director|actuary|beneficial owner|mlro|chairman|chairperson|secretary|manager|witness|declarant|spouse|contact person)\b/;
const NOT_A_PERSON = /\b(legal|business|trading|company|entity|branch|plan|fund|provider|reference|list|firm)\b/;

/** Letters of any language with single spaces, hyphens, apostrophes or full stops between or after them. */
const PERSON_NAME = /^\p{L}[\p{L}\p{M}]*\.?(?:[ '’-]\p{L}[\p{L}\p{M}]*\.?)*$/u;

export const PERSON_NAME_MESSAGE = 'Enter the person’s name only, using letters. Spaces, hyphens, apostrophes and full stops are allowed.';

export function isPersonNameField(field: NameField): boolean {
  if (field.type !== 'text') return false;
  const text = `${field.label || ''} ${field.fieldName || ''}`.replace(/_/g, ' ').toLowerCase();
  // The AML/CFT form identifies this person's name by the role alone.
  if (/^money laundering reporting officer(?:\s*\(mlro\))?$/.test((field.label || '').trim().toLowerCase())) return true;
  if (!/\bname\b/.test(text) || text.length > 80) return false;
  return !NOT_A_PERSON.test(text) && (PERSON_ROLE.test(text) || /\b(full|first|middle|last|given|family|sur)\s*name\b/.test(text) || text.trim() === 'name');
}

/** Refuse signs and symbols-only input without rewriting the applicant's text. */
export function personNameInputAllowed(field: NameField, value: string): boolean {
  if (!isPersonNameField(field) || !value.trim()) return true;
  return /^[\p{L}\p{M} '’.-]+$/u.test(value) && /\p{L}/u.test(value);
}

/** Message for a typed answer that is not a person's name, or null. */
export function personNameError(field: NameField, value: unknown): string | null {
  if (!isPersonNameField(field) || typeof value !== 'string') return null;
  const text = value.trim().replace(/\s+/g, ' ');
  if (!text) return null;
  return PERSON_NAME.test(text) && /\p{L}.*\p{L}/u.test(text) ? null : PERSON_NAME_MESSAGE;
}
