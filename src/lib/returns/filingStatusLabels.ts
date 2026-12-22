/**
 * Friendly, non-technical labels for canonical return filing statuses.
 * Canonical status strings remain the internal truth — this only affects UI copy.
 */
export const FILING_STATUS_LABELS: Record<string, string> = {
  DRAFT: 'Draft',
  IN_PROGRESS: 'In progress',
  SUBMITTED: 'Submitted',
  UNDER_REVIEW: 'Under review',
  CORRECTION_REQUESTED: 'Correction requested',
  REJECTED: 'Correction requested',
  ACCEPTED: 'Accepted',
  COMPLETED: 'Completed',
  WITHDRAWN: 'Withdrawn',
};

export function filingStatusLabel(status?: string | null): string {
  if (!status) return 'Not started';
  return FILING_STATUS_LABELS[status] ?? status.replace(/_/g, ' ').toLowerCase();
}

/** Statuses that must never lead to a new filing being created. */
export const SUBMITTED_STATUSES = ['SUBMITTED', 'UNDER_REVIEW', 'ACCEPTED', 'COMPLETED'];

export function isSubmittedStatus(status?: string | null) {
  return !!status && SUBMITTED_STATUSES.includes(status);
}

export function isCorrectionStatus(status?: string | null) {
  return status === 'CORRECTION_REQUESTED' || status === 'REJECTED';
}

/** Quarter number derived from the configured period start (1-4). */
export function quarterOfPeriod(periodStart: string): number {
  const month = new Date(periodStart).getUTCMonth();
  return Math.floor(month / 3) + 1;
}

/**
 * New Return period choice: whenever a return has more than one period in the
 * chosen year the filer must pick one, whatever the frequency (a monthly return
 * has up to twelve). Quarterly periods are named by quarter; others by their label.
 */
export function needsPeriodChoice(periodCount: number): boolean {
  return periodCount > 1;
}

export function periodChoiceLabel(frequency: string | null | undefined, period: { period_start: string; period_label: string }): string {
  return (frequency ?? '').toUpperCase() === 'QUARTERLY'
    ? `Q${quarterOfPeriod(period.period_start)} — ${period.period_label}`
    : period.period_label;
}
