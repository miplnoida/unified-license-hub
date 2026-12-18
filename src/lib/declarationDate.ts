import type { RegStep } from '@/types/registrationForm';

export const DECLARATION_DATE_PAST_MESSAGE = 'Declaration date cannot be in the past.';

interface DeclarationDateField {
  type: string;
  label?: string;
  fieldName?: string;
}

const EXPLICIT_DECLARATION_LABELS = new Set([
  'declaration date',
  'date of declaration',
  'signature date',
  'date of signature',
  'date signed',
  'signing date',
  'date of signing',
  'attestation date',
  'date of attestation',
]);

const EXPLICIT_DECLARATION_KEYS = new Set([
  'declaration_date',
  'declarant_date',
  'signature_date',
  'signatory_date',
  'signing_date',
  'date_signed',
  'signed_date',
  'attestation_date',
  'date_of_declaration',
  'date_of_signature',
  'date_of_signing',
  'date_of_attestation',
]);

const words = (value?: string) => (value || '').toLowerCase().replace(/[^a-z0-9]+/g, ' ').trim();
const key = (value?: string) => words(value).replace(/ /g, '_');

/** Only declaration/signing dates: historical business and identity dates stay editable. */
export function isDeclarationDateField(field: DeclarationDateField, sectionTitle?: string): boolean {
  if (field.type !== 'date') return false;
  const label = words(field.label);
  const fieldKey = key(field.fieldName);
  if (EXPLICIT_DECLARATION_LABELS.has(label) || EXPLICIT_DECLARATION_KEYS.has(fieldKey)) return true;

  const declarationSection = /\b(declarations?|acknowledg(e)?ments?|attestations?)\b/.test(words(sectionTitle));
  return declarationSection && label === 'date';
}

/** The current calendar date in the applicant's browser, in native date-input format. */
export function currentDateInputValue(now: Date = new Date()): string {
  return `${String(now.getFullYear()).padStart(4, '0')}-${String(now.getMonth() + 1).padStart(2, '0')}-${String(now.getDate()).padStart(2, '0')}`;
}

/** Empty and malformed values retain their existing required/format handling. */
export function declarationDateError(value: unknown, now: Date = new Date()): string | null {
  if (typeof value !== 'string' || !/^\d{4}-\d{2}-\d{2}$/.test(value)) return null;
  return value < currentDateInputValue(now) ? DECLARATION_DATE_PAST_MESSAGE : null;
}

export interface RegistrationDeclarationDateIssue {
  stepId: string;
  fieldName: string;
  label: string;
  message: string;
}

/** Final registration/resubmission check, including repeatable declaration steps. */
export function registrationDeclarationDateErrors(
  schema: RegStep[],
  answers: Record<string, unknown>,
  now: Date = new Date(),
): RegistrationDeclarationDateIssue[] {
  const issues: RegistrationDeclarationDateIssue[] = [];
  for (const step of schema) {
    const baseNames = step.rows.flatMap((row) => row.columns.map((column) => column.field?.fieldName).filter(Boolean) as string[]);
    let entryCount = 1;
    if (step.isRepeatable) {
      for (const answerKey of Object.keys(answers)) {
        const match = answerKey.match(/^(.+)__(\d+)$/);
        if (!match || !baseNames.includes(match[1])) continue;
        entryCount = Math.max(entryCount, Number(match[2]) + 1);
      }
    }
    for (const row of step.rows) {
      for (const column of row.columns) {
        const field = column.field;
        if (!field || !isDeclarationDateField(field, step.title)) continue;
        for (let entryIndex = 0; entryIndex < entryCount; entryIndex++) {
          const fieldName = entryIndex === 0 ? field.fieldName : `${field.fieldName}__${entryIndex}`;
          const message = declarationDateError(answers[fieldName], now);
          if (message) issues.push({ stepId: step.id, fieldName, label: field.label || field.fieldName, message });
        }
      }
    }
  }
  return issues;
}
