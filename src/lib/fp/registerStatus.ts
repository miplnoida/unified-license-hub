/**
 * Individual Register: three separate facts per person, never merged into one
 * label — the record's own status, the appointment position, and the current
 * Fit & Proper determination. All three are read from saved data.
 */
export interface RegisterRole { individual_id: string; is_current: boolean | null }
export interface RegisterDetermination { individual_id: string; outcome: string | null }

export type AppointmentState = 'current' | 'ceased' | 'none';

export interface AppointmentPosition { state: AppointmentState; current: number; ceased: number; label: string }

export function appointmentPosition(roles: ReadonlyArray<RegisterRole>, individualId: string): AppointmentPosition {
  const own = roles.filter((r) => r.individual_id === individualId);
  const current = own.filter((r) => r.is_current === true).length;
  const ceased = own.length - current;
  if (current > 0) {
    return { state: 'current', current, ceased, label: `${current} current${ceased ? `, ${ceased} ceased` : ''}` };
  }
  if (ceased > 0) return { state: 'ceased', current, ceased, label: `Ceased (${ceased})` };
  return { state: 'none', current, ceased, label: 'No appointment' };
}

export type DeterminationTone = 'positive' | 'conditional' | 'adverse' | 'neutral';

const OUTCOME_LABEL: Record<string, { label: string; tone: DeterminationTone }> = {
  fit: { label: 'Fit', tone: 'positive' },
  approved: { label: 'Fit', tone: 'positive' },
  conditional: { label: 'Conditionally Fit', tone: 'conditional' },
  fit_with_conditions: { label: 'Conditionally Fit', tone: 'conditional' },
  not_fit: { label: 'Not Fit', tone: 'adverse' },
  rejected: { label: 'Not Fit', tone: 'adverse' },
  deferred: { label: 'Deferred', tone: 'neutral' },
};

export function determinationLabel(outcome: string | null | undefined): { label: string; tone: DeterminationTone } {
  if (!outcome) return { label: 'Not determined', tone: 'neutral' };
  const known = OUTCOME_LABEL[outcome.toLowerCase()];
  return known ?? { label: outcome.replace(/_/g, ' '), tone: 'neutral' };
}

export function currentDetermination(
  determinations: ReadonlyArray<RegisterDetermination>,
  individualId: string,
): { label: string; tone: DeterminationTone } {
  return determinationLabel(determinations.find((d) => d.individual_id === individualId)?.outcome);
}
