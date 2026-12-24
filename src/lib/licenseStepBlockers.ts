export interface StepBlocker { key: string; label: string; href?: string }
export interface StepInputRequirement { key: string; required?: boolean }

/**
 * Blockers that still stop a licence step once the officer's own entries are
 * counted. "Legal basis must be recorded" is settled by the Legal basis box of
 * the same step, so it stops the step only while that box is empty or absent.
 * Every other blocker always stands; the server judges the step again.
 */
export function effectiveStepBlockers(
  blockers: StepBlocker[] | null | undefined,
  requirements: StepInputRequirement[] | null | undefined,
  fields: Record<string, string | undefined>,
): StepBlocker[] {
  const asksLegalBasis = (requirements ?? []).some((r) => r.key === 'legal_basis');
  const legalBasisGiven = asksLegalBasis && (fields.legal_basis ?? '').trim().length > 0;
  return (blockers ?? []).filter((b) => !(b.key === 'LEGAL_BASIS' && legalBasisGiven));
}

/** Plain wording for a refused licence step; the server's own explanation is used when it gives one. */
export function stepErrorMessage(error: unknown): string {
  const err = (error ?? {}) as { message?: string; details?: string };
  const code = err.message ?? '';
  const details = err.details ?? '';
  if (code.includes('BLOCKED') && details) {
    try {
      const labels = (JSON.parse(details) as StepBlocker[]).map((b) => b.label).filter(Boolean);
      if (labels.length) return labels.join('. ');
    } catch {
      return details;
    }
  }
  if (code.includes('REASON_REQUIRED')) return 'A rationale of at least 10 characters is required.';
  if (code.includes('INVALID_FROM_STATE')) return 'The licence is not in a valid state for this action.';
  if (code.includes('RENEWAL_ALREADY_OPEN')) return 'A renewal is already open for this licence.';
  if (code.includes('NO_OPEN_RENEWAL')) return 'There is no open renewal to decide.';
  if (code.includes('FORBIDDEN')) return 'You do not hold the authority for this action.';
  // An optional reference box (such as Correspondence thread) holds something that is not a record reference.
  if (code.includes('invalid input syntax for type uuid')) return 'A reference field holds text that is not an existing record. Clear it, or enter the reference of an existing record, and try again.';
  return details || code || 'Action failed';
}
