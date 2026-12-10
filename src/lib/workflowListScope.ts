/**
 * Approval Workflows list scope.
 *
 * The list always starts from every workflow the account may read (the server
 * decides that). The regulator filter only narrows what is shown; it is never
 * taken from a preference remembered in one browser, so the same account sees
 * the same list everywhere.
 */
export const ALL_REGULATORS = 'all';
export const NO_REGULATOR = 'none';

export interface ScopedWorkflow { id: string; regulator_id: string | null }
export interface RegulatorName { id: string; name: string }

/** Any value that is not a known choice falls back to "All regulators". */
export function normaliseRegulatorFilter(value: string | null | undefined, workflows: ScopedWorkflow[]): string {
  if (!value || value === ALL_REGULATORS) return ALL_REGULATORS;
  if (value === NO_REGULATOR) return workflows.some(w => !w.regulator_id) ? NO_REGULATOR : ALL_REGULATORS;
  return workflows.some(w => w.regulator_id === value) ? value : ALL_REGULATORS;
}

export function filterWorkflowsByRegulator<T extends ScopedWorkflow>(workflows: T[], filter: string): T[] {
  if (filter === ALL_REGULATORS) return workflows;
  if (filter === NO_REGULATOR) return workflows.filter(w => !w.regulator_id);
  return workflows.filter(w => w.regulator_id === filter);
}

export function workflowRegulatorLabel(regulatorId: string | null, regulators: RegulatorName[]): string {
  if (!regulatorId) return 'No regulator';
  return regulators.find(r => r.id === regulatorId)?.name ?? 'Regulator not available';
}

/** Filter choices: only regulators that actually hold a listed workflow, with counts. */
export function workflowRegulatorOptions(workflows: ScopedWorkflow[], regulators: RegulatorName[]) {
  const counts = new Map<string, number>();
  for (const w of workflows) {
    const key = w.regulator_id ?? NO_REGULATOR;
    counts.set(key, (counts.get(key) ?? 0) + 1);
  }
  return [...counts.entries()]
    .map(([value, count]) => ({
      value,
      count,
      label: workflowRegulatorLabel(value === NO_REGULATOR ? null : value, regulators),
    }))
    .sort((a, b) => (a.value === NO_REGULATOR ? 1 : b.value === NO_REGULATOR ? -1 : a.label.localeCompare(b.label)));
}

export type WorkflowListState = 'loading' | 'error' | 'empty' | 'filtered-empty' | 'list';

/** A failed or unfinished read is never reported as an empty list. */
export function workflowListState(input: {
  loading: boolean;
  failed: boolean;
  total: number;
  visible: number;
}): WorkflowListState {
  if (input.failed) return 'error';
  if (input.loading) return 'loading';
  if (input.total === 0) return 'empty';
  if (input.visible === 0) return 'filtered-empty';
  return 'list';
}
