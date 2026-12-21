/**
 * Turns a refusal from the licence-condition commands into a sentence the officer or
 * institution user can act on. The server answers with a short code and, sometimes, a detail.
 */
const MESSAGES: Record<string, string> = {
  BLOCKED: 'This condition cannot be marked satisfied yet.',
  FORBIDDEN: 'You are not authorised to do this for this licence. Institution evidence is submitted by the institution\'s approved portal users.',
  INVALID_FROM_STATE: 'This condition is already concluded.',
  REASON_REQUIRED: 'Enter a rationale of at least 10 characters.',
  EVIDENCE_SUMMARY_REQUIRED: 'Enter a summary of the evidence.',
  CONDITION_NOT_FOUND: 'This condition could not be found. Refresh the page and try again.',
  UNKNOWN_ACTION: 'This decision is not available for the condition.',
};

export function licenseConditionErrorMessage(error: unknown, fallback: string): string {
  const e = (error ?? {}) as { message?: unknown; details?: unknown };
  const code = typeof e.message === 'string' ? e.message.trim() : '';
  const detail = typeof e.details === 'string' ? e.details.trim() : '';
  const known = MESSAGES[code];
  if (known) return detail && code === 'BLOCKED' ? `${known} ${detail}` : known;
  return code || fallback;
}
