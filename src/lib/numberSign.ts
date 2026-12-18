/**
 * Sign rules for form answers.
 *
 * - Whole-number fields (counts, quantities) refuse negative values unless the
 *   form designer allows them, sets a negative minimum, or the label names a
 *   signed quantity (profit/loss, change, variance …).
 * - Decimal fields keep accepting negatives (financial figures) unless the
 *   designer sets a minimum of zero or more, or switches negatives off.
 * - Text fields that hold an identifier ("… Number", "… No.") may not start
 *   with a minus sign.
 */
type SignField = {
  type?: string;
  label?: string;
  validation?: { min?: number; allowNegative?: boolean } | null;
};

const SIGNED_LABEL = /(loss|profit|surplus|deficit|\bnet\b|change|variance|movement|adjust|gain|difference|balance)/i;
const IDENTIFIER_LABEL = /\b(number|no\.?|num\.?)(\s*\(.*\))?\s*$|registration\s+(number|no)/i;

export function allowsNegativeNumber(field: SignField): boolean {
  const v = field.validation;
  if (typeof v?.allowNegative === 'boolean') return v.allowNegative;
  if (typeof v?.min === 'number') return v.min < 0;
  if (field.type === 'decimal') return true;
  return SIGNED_LABEL.test(field.label || '');
}

export function isNegativeEntry(value: unknown): boolean {
  if (value === null || value === undefined || value === '') return false;
  if (typeof value === 'number') return value < 0;
  return String(value).trim().startsWith('-');
}

/** Error text for a number answer that breaks the sign rule, or null. */
export function negativeNumberError(field: SignField, value: unknown): string | null {
  if (allowsNegativeNumber(field)) return null;
  return isNegativeEntry(value) ? 'Negative values are not allowed' : null;
}

export function isIdentifierTextField(field: SignField): boolean {
  return field.type === 'text' && IDENTIFIER_LABEL.test(field.label || '');
}

/** Error text for an identifier-style text answer starting with a minus sign, or null. */
export function identifierSignError(field: SignField, value: unknown): string | null {
  if (!isIdentifierTextField(field)) return null;
  return isNegativeEntry(value) ? `${field.label || 'This field'} cannot start with a minus sign` : null;
}

/** Removes leading minus signs (used while typing in identifier fields). */
export function stripLeadingMinus(text: string): string {
  return text.replace(/^\s*-+/, '');
}

/** Key handler: blocks the minus key in number inputs that refuse negatives. */
export function blockMinusKey(e: { key: string; preventDefault: () => void }) {
  if (e.key === '-' || e.key === 'Subtract') e.preventDefault();
}

/**
 * Key handler for number inputs: the plus sign is never accepted, and the
 * minus sign only where the field accepts negative values.
 */
export function blockSignKeys(allowNegative: boolean) {
  return (e: { key: string; preventDefault: () => void }) => {
    if (e.key === '+' || e.key === 'Add') { e.preventDefault(); return; }
    if (!allowNegative) blockMinusKey(e);
  };
}

/** True when pasted text carries a sign the number input refuses. */
export function pastedSignRefused(text: string, allowNegative: boolean): boolean {
  if (text.includes('+')) return true;
  return !allowNegative && text.includes('-');
}

/** Paste handler matching `blockSignKeys`. */
export function blockSignPaste(allowNegative: boolean) {
  return (e: { clipboardData: { getData: (t: string) => string }; preventDefault: () => void }) => {
    if (pastedSignRefused(e.clipboardData.getData('text'), allowNegative)) e.preventDefault();
  };
}

/** Shared number controls refuse plus insertion regardless of input method. */
export function numberPlusRefused(text: string | null | undefined): boolean {
  return !!text?.includes('+');
}

/**
 * Whether a typed number may replace the one in the box. A minus sign or extra
 * digits are refused only when the edit adds them: an older saved answer that
 * already breaks the rule can still be shortened or erased.
 */
export function numberEntryAllowed(raw: string, previous: unknown, allowNegative: boolean, maxDigits: number): boolean {
  const before = previous == null ? '' : String(previous);
  if (!allowNegative && raw.trim().startsWith('-') && !before.trim().startsWith('-')) return false;
  const digits = raw.replace(/\D/g, '').length;
  return digits <= maxDigits || digits < before.replace(/\D/g, '').length;
}
