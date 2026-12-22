/** Amounts alone never prove eligibility: missing fee configuration can look like zero. */
export function paymentSubmissionAllowed(state: unknown): boolean {
  const value = state as { ok?: unknown; submission_eligible?: unknown } | null;
  return value?.ok === true && value.submission_eligible === true;
}

export function zeroFeeNeedsConfirmation(basis: unknown, lines: unknown, assessmentFound: boolean): boolean {
  return !assessmentFound && basis === 'WAIVED_OR_ZERO_RATED' && Array.isArray(lines) && lines.length > 0;
}