/**
 * Returns form checks (RET-07) — screen-side mirror of the server commands
 * `returns_save_form_check` / `returns_set_form_check_active`.
 *
 * A form check is "one number field equals the sum of other number fields,
 * within a tolerance". The server remains the boundary; these helpers only
 * give the same answer early, in the same words.
 */
export const NUMERIC_FIELD_TYPES = ['number', 'decimal', 'calculated'] as const;
export const DEACTIVATE_REASON_MIN = 10;
export const MAX_ADDED_FIELDS = 20;
const CODE_PATTERN = /^[A-Z][A-Z0-9_]{2,63}$/;

export interface FormCheckField {
  field_name: string;
  field_type: string | null;
  label?: string | null;
}

export interface FormCheckInput {
  form_template_id: string;
  rule_code: string;
  label: string;
  message_template: string;
  lhs_field: string;
  rhs_fields: string[];
  tolerance: string;
  severity: string;
}

export type FormCheckProblems = Partial<Record<keyof FormCheckInput, string>>;

export function isNumericFieldType(type: string | null | undefined): boolean {
  return !!type && (NUMERIC_FIELD_TYPES as readonly string[]).includes(type);
}

/** Number fields of the published version, the only ones a check may use. */
export function numericFields(fields: FormCheckField[]): FormCheckField[] {
  return fields.filter((f) => isNumericFieldType(f.field_type));
}

export function normaliseCode(code: string): string {
  return code.trim().toUpperCase();
}

function fieldProblem(name: string, fields: FormCheckField[], numericOnly: boolean): string | null {
  const hit = fields.find((f) => f.field_name === name);
  // When only the number fields are known, a missing name is either absent or not a number.
  if (!hit && numericOnly) return `Field '${name}' is not a number field on the published version of this form`;
  if (!hit) return `Field '${name}' is not on the published version of this form`;
  if (!isNumericFieldType(hit.field_type)) return `Field '${name}' is not a number field`;
  return null;
}

/**
 * Problems with a form check before it is sent. `fields` are the fields of
 * the form's currently published version (null while they are not known, in
 * which case field existence is left to the server).
 */
export function formCheckProblems(
  input: FormCheckInput,
  opts: { isNew: boolean; fields: FormCheckField[] | null; hasPublishedVersion?: boolean; numericOnly?: boolean },
): FormCheckProblems {
  const problems: FormCheckProblems = {};
  if (opts.isNew) {
    if (!input.form_template_id) problems.form_template_id = 'A form is required';
    else if (opts.hasPublishedVersion === false) problems.form_template_id = 'This form has no published version';
    if (!CODE_PATTERN.test(normaliseCode(input.rule_code))) {
      problems.rule_code = 'Code must be 3 to 64 characters: capital letters, digits and underscores, starting with a letter';
    }
  }
  const label = input.label.trim();
  if (label.length < 3 || label.length > 200) problems.label = 'Name must be between 3 and 200 characters';
  const message = input.message_template.trim();
  if (message.length < 10 || message.length > 1000) problems.message_template = 'Message must be between 10 and 1000 characters';
  if (input.severity !== 'ERROR' && input.severity !== 'WARNING') problems.severity = 'Severity must be ERROR or WARNING';

  const tolerance = input.tolerance.trim();
  if (tolerance !== '' && !/^\d+(\.\d+)?$/.test(tolerance)) problems.tolerance = 'Tolerance must be zero or more';

  const lhs = input.lhs_field.trim();
  const rhs = input.rhs_fields.map((f) => f.trim()).filter(Boolean);
  if (!lhs) problems.lhs_field = 'A total field is required';
  else if (opts.fields) {
    const p = fieldProblem(lhs, opts.fields, !!opts.numericOnly);
    if (p) problems.lhs_field = p;
  }
  if (rhs.length === 0) problems.rhs_fields = 'At least one field to add up is required';
  else if (rhs.length > MAX_ADDED_FIELDS) problems.rhs_fields = `No more than ${MAX_ADDED_FIELDS} fields can be added up in one check`;
  else if (new Set(rhs).size !== rhs.length) problems.rhs_fields = 'A field can be added up only once';
  else if (lhs && rhs.includes(lhs)) problems.rhs_fields = `The total field '${lhs}' cannot also be one of the fields added up`;
  else if (opts.fields) {
    for (const name of rhs) {
      const p = fieldProblem(name, opts.fields, !!opts.numericOnly);
      if (p) { problems.rhs_fields = p; break; }
    }
  }
  return problems;
}

/** Deactivating needs a reason of at least 10 characters after trimming. */
export function deactivateReasonProblem(reason: string | null | undefined): string | null {
  return (reason ?? '').trim().length >= DEACTIVATE_REASON_MIN
    ? null
    : 'A reason of at least 10 characters is required to deactivate a form check';
}

/** "Total assets = Total liabilities + Total capital" using labels when known. */
export function formCheckRuleText(
  lhs: string,
  rhs: string[],
  fields: FormCheckField[] = [],
): string {
  const name = (key: string) => fields.find((f) => f.field_name === key)?.label?.trim() || key;
  return `${name(lhs)} = ${rhs.map(name).join(' + ')}`;
}

/** Only checks whose form belongs to the working regulator are listed. */
export function checksForRegulator<T extends { regulator_id: string | null }>(
  checks: T[],
  activeRegulatorId: string | null,
): T[] {
  if (!activeRegulatorId) return [];
  return checks.filter((c) => c.regulator_id === activeRegulatorId);
}
