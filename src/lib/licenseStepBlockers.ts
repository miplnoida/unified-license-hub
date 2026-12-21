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
