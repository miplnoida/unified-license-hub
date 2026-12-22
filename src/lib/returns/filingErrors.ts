/**
 * Plain wording for a refusal met by an institution user while starting,
 * saving or submitting a return. The server answers "CODE" or "CODE: sentence".
 */
const CODES: [RegExp, string][] = [
  [/^REGULATOR_MONETARY_CONFIG_MISSING/, 'This return cannot be started yet because the regulator has not completed its currency setup. Please contact the regulator.'],
  [/^ENTITY_REGULATOR_UNRESOLVED/, 'This return cannot be started because no regulator is recorded for your institution. Please contact the regulator.'],
  [/return_filing_extensions_one_open/, 'An extension request for this period is already awaiting a decision.'],
  [/^RETURN_WORKFLOW_NOT_CONFIGURED/, 'This return cannot be submitted yet because the regulator has not set up its review steps. Please contact the regulator.'],
];

export function returnFilingErrorMessage(error: unknown, fallback = 'The action could not be completed.'): string {
  const text = typeof error === 'string' ? error : (error as { message?: unknown } | null)?.message;
  const raw = typeof text === 'string' ? text.trim() : '';
  if (!raw) return fallback;
  for (const [pattern, message] of CODES) if (pattern.test(raw)) return message;
  const coded = raw.match(/^[A-Z][A-Z0-9_]+:\s*([\s\S]+)$/);
  if (!coded) return raw;
  const sentence = coded[1].trim();
  return sentence.charAt(0).toUpperCase() + sentence.slice(1) + (/[.!?]$/.test(sentence) ? '' : '.');
}
