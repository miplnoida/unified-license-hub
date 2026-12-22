/**
 * Turns a refusal from the returns-configuration commands into a sentence an
 * administrator can act on. The server answers either "CODE: sentence" or, for
 * a rule kept by the database itself, a technical constraint message.
 */
const TECHNICAL: [RegExp, string][] = [
  [/return_definitions_code_key/, 'Another return already uses this code.'],
  [/reporting_obligation_rules_code_key/, 'Another rule already uses this code.'],
  [/return_definition_forms_[a-z_]*_key/, 'This form is already assigned to the return.'],
  [/due_days_after_period_end_check/, 'Due days cannot be negative.'],
  [/frequency(_override)?_check/, 'Choose a frequency from the list.'],
  [/Not authorised for returns/i, 'You are not authorised to change the returns configuration.'],
];

export function returnsConfigErrorMessage(error: unknown, fallback = 'The change could not be saved.'): string {
  const text = (typeof error === 'string' ? error : (error as { message?: unknown } | null)?.message);
  const raw = typeof text === 'string' ? text.trim() : '';
  if (!raw) return fallback;
  for (const [pattern, message] of TECHNICAL) if (pattern.test(raw)) return message;
  const coded = raw.match(/^[A-Z][A-Z0-9_]+:\s*([\s\S]+)$/);
  if (!coded) return raw;
  const sentence = coded[1].trim();
  return sentence.charAt(0).toUpperCase() + sentence.slice(1) + (/[.!?]$/.test(sentence) ? '' : '.');
}
