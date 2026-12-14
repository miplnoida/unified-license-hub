/**
 * Reference / cheque number rules for the Record offline payment window.
 * One rule per offline payment method; the screen shows the message under the
 * field and keeps "Submit payment" disabled until the reference passes.
 *
 * A reference that passes is only well formed: the payment still waits for
 * Finance to verify it against the proof, amount, date and bank.
 */
export type OfflineReferenceKind = 'reference' | 'digits';

export interface OfflineReferenceRule {
  kind: OfflineReferenceKind;
  min: number;
  max: number;
  /** Fewest digits a letter-and-digit reference must contain. */
  minDigits: number;
  message: string;
}

const TRANSFER: OfflineReferenceRule = {
  kind: 'reference', min: 6, max: 35, minDigits: 3,
  message: 'Please enter a valid bank transaction reference number.',
};

export const OFFLINE_REFERENCE_RULES: Record<string, OfflineReferenceRule> = {
  bank_transfer: TRANSFER,
  wire_transfer: TRANSFER,
  cheque: { kind: 'digits', min: 6, max: 10, minDigits: 6, message: 'Please enter a valid numeric cheque number.' },
  manager_cheque: {
    kind: 'digits', min: 6, max: 12, minDigits: 6,
    message: "Please enter a valid numeric manager's cheque number.",
  },
  demand_draft: {
    kind: 'digits', min: 6, max: 12, minDigits: 6,
    message: 'Please enter a valid numeric demand draft number.',
  },
  cash: {
    kind: 'reference', min: 4, max: 20, minDigits: 3,
    message: 'Please enter a valid deposit slip or receipt reference.',
  },
};

export const DUPLICATE_REFERENCE_MESSAGE =
  'This payment reference has already been submitted. Please verify your payment details.';

const PLACEHOLDER_WORDS = new Set(['test', 'na', 'none', 'nil', 'null', 'unknown', 'tbc', 'tbd', 'sample', 'dummy']);

/** The form the server compares references in: letters and digits only, lower case. */
export const normaliseOfflineReference = (value: string): string =>
  (value || '').replace(/[^a-zA-Z0-9]/g, '').toLowerCase();

/** Length guidance shown under the field for the selected method. */
export function offlineReferenceHint(method: string): string {
  const rule = OFFLINE_REFERENCE_RULES[method];
  if (!rule) return '';
  return rule.kind === 'digits'
    ? `Digits only, ${rule.min} to ${rule.max} digits. Leading zeros are kept.`
    : `${rule.min} to ${rule.max} characters: letters, digits, hyphen (-) or slash (/), with at least ${rule.minDigits} digits.`;
}

/** The message to show under the field, or null when the reference is acceptable. */
export function offlineReferenceError(method: string, value: string): string | null {
  const rule = OFFLINE_REFERENCE_RULES[method];
  if (!rule) return 'Select a payment method first.';
  const text = (value ?? '').trim();
  if (!text) return rule.message;
  if (text.length < rule.min || text.length > rule.max) return rule.message;
  if (rule.kind === 'digits') {
    if (!/^[0-9]+$/.test(text)) return rule.message;
  } else {
    // Letters and digits, separated by single hyphens or slashes; no spaces, symbols or emoji.
    if (!/^[A-Za-z0-9]+(?:[-/][A-Za-z0-9]+)*$/.test(text)) return rule.message;
    if ((text.match(/[0-9]/g) || []).length < rule.minDigits) return rule.message;
  }
  // Placeholder entries: one repeated character (000000, XXXXXX) or a filler word.
  const norm = normaliseOfflineReference(text);
  if (/^(.)\1*$/.test(norm)) return rule.message;
  if (PLACEHOLDER_WORDS.has(norm.replace(/[0-9]/g, ''))) return rule.message;
  return null;
}
