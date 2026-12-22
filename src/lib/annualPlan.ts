/**
 * Risk-based annual supervisory plan: client mirror of the server rules in
 * `supervisory_annual_plan_create` and the plan change routines. The server
 * decides; these helpers only prefill, pre-check and explain.
 */
export type PlanPriority = 'HIGH' | 'PLANNED' | 'MONITOR';

export const PRIORITY_LABEL: Record<PlanPriority, string> = {
  HIGH: 'High',
  PLANNED: 'Planned',
  MONITOR: 'Monitor',
};

/** Priority follows the published rating: 4-5 high, 3 planned, 1-2 monitor. */
export function priorityForRating(rating?: string | null): PlanPriority | null {
  const first = (rating ?? '').trim().charAt(0);
  if (first === '4' || first === '5') return 'HIGH';
  if (first === '3') return 'PLANNED';
  if (first === '1' || first === '2') return 'MONITOR';
  return null;
}

/** Suggested activity for a priority; the planner may choose another one. */
export function suggestedEngagement(priority: PlanPriority | null): string {
  if (priority === 'HIGH') return 'FULL_SCOPE_ONSITE';
  if (priority === 'PLANNED') return 'TARGETED_ONSITE';
  return 'OFFSITE_REVIEW';
}

export interface DraftActivity {
  entity_id: string;
  entity_name: string;
  engagement_type: string;
  owner_id: string;
  planned_days: string;
  due_date: string;
}

export interface AnnualPlanDraft {
  periodLabel: string;
  title: string;
  objective: string;
  startDate: string;
  targetCompletion: string;
  activities: DraftActivity[];
}

export function validateAnnualPlanDraft(d: AnnualPlanDraft): string[] {
  const errors: string[] = [];
  if (!/^\d{4}$/.test(d.periodLabel.trim())) errors.push('Enter the plan year as four digits.');
  if (d.title.trim().length < 5) errors.push('Enter a plan title of at least 5 characters.');
  if (d.objective.trim().length < 10) errors.push('Record the supervisory objective (at least 10 characters).');
  if (!d.startDate || !d.targetCompletion || d.targetCompletion <= d.startDate) {
    errors.push('Enter a start date and a later completion date.');
  }
  if (d.activities.length === 0) errors.push('Include at least one institution in the plan.');
  d.activities.forEach((a) => {
    if (!a.engagement_type) errors.push(`Choose the type of activity for ${a.entity_name}.`);
    if (!a.owner_id) errors.push(`Assign an officer to ${a.entity_name}.`);
    const days = Number(a.planned_days);
    if (!a.planned_days || !Number.isFinite(days) || days <= 0 || days > 365) {
      errors.push(`Planned days for ${a.entity_name} must be between 1 and 365.`);
    }
    if (!a.due_date || (d.startDate && a.due_date < d.startDate) || (d.targetCompletion && a.due_date > d.targetCompletion)) {
      errors.push(`The due date for ${a.entity_name} must fall inside the plan period.`);
    }
  });
  return errors;
}

export interface WorkloadItem {
  owner_id: string | null;
  owner_name?: string | null;
  planned_days?: number | string | null;
  status: string;
  bucket?: string | null;
}

export interface WorkloadRow {
  owner_id: string;
  owner_name: string;
  activities: number;
  open: number;
  overdue: number;
  planned_days: number;
}

/** Workload per officer; cancelled activities carry no workload. */
export function planWorkload(items: WorkloadItem[]): WorkloadRow[] {
  const map = new Map<string, WorkloadRow>();
  items.filter((i) => i.status !== 'CANCELLED').forEach((i) => {
    const key = i.owner_id ?? 'unassigned';
    const row = map.get(key) ?? { owner_id: key, owner_name: i.owner_name || 'Not assigned', activities: 0, open: 0, overdue: 0, planned_days: 0 };
    row.activities += 1;
    row.planned_days += Number(i.planned_days ?? 0) || 0;
    if (i.status !== 'COMPLETED') row.open += 1;
    if (i.bucket === 'OVERDUE') row.overdue += 1;
    map.set(key, row);
  });
  return [...map.values()].sort((a, b) => b.planned_days - a.planned_days || a.owner_name.localeCompare(b.owner_name));
}

export type ScheduleBucket = 'SCHEDULED' | 'OVERDUE' | 'COMPLETED' | 'CANCELLED';

/** Same rule as the server view `supervisory_plan_schedule`. */
export function scheduleBucket(status: string, dueDate: string | null | undefined, today: string): ScheduleBucket {
  if (status === 'COMPLETED') return 'COMPLETED';
  if (status === 'CANCELLED') return 'CANCELLED';
  return dueDate && dueDate < today ? 'OVERDUE' : 'SCHEDULED';
}

const REFUSALS: Array<[RegExp, string | ((m: RegExpMatchArray) => string)]> = [
  [/risk_rating_missing:\s*(.+)$/i, (m) => `The plan cannot be created: ${m[1].trim()}. Publish a risk rating for that institution first.`],
  [/annual_plan_exists/i, 'An annual plan for this year already exists for this regulator. Open that plan instead.'],
  [/mixed_regulators/i, 'An annual plan covers the institutions of one regulator. Remove the institutions of other regulators.'],
  [/officer_not_eligible/i, 'The assigned officer must be a staff member responsible for that institution.'],
  [/officer_required/i, 'Choose a different officer.'],
  [/due_date_invalid:\s*(.+)$/i, (m) => `${m[1].trim().replace(/^./, (c) => c.toUpperCase())}.`],
  [/planned_days_invalid:\s*(.+)$/i, (m) => `${m[1].trim().replace(/^./, (c) => c.toUpperCase())}.`],
  [/duplicate_institution/i, 'An institution is planned more than once.'],
  [/reason_required/i, 'Give a reason of at least 10 characters.'],
  [/scope_required/i, 'Describe the amended scope in at least 10 characters, different from the current scope.'],
  [/change_pending|supervisory_plan_change_one_pending/i, 'The same change is already waiting for approval.'],
  [/plan_change_pending/i, 'Decide the pending plan changes before this step.'],
  [/change_decided/i, 'This change was already decided. Refresh the page.'],
  [/requested the change cannot decide/i, 'A plan change must be decided by a different officer from the one who requested it.'],
  [/plan_closed|activity_closed/i, 'This plan or activity is finished and can no longer be changed.'],
  [/plan_not_approved/i, 'Activities can start only after the plan is approved.'],
  [/outcome_required/i, 'Record the outcome in at least 10 characters.'],
  [/examination_open:\s*(.+)$/i, (m) => `The activity cannot be completed yet: ${m[1].trim()}.`],
  [/activity_has_examination/i, 'An examination was already opened for this activity.'],
  [/lead_examiner_not_eligible/i, 'The lead examiner must be an examination officer responsible for this institution.'],
  [/outside your supervisory scope|out[_ ]of[_ ]scope/i, 'This is outside your supervisory responsibilities.'],
  [/not[_ ]authori[sz]ed|permission|42501/i, 'You do not have permission to do this.'],
  [/(period_required|title_required|objective_required|dates_invalid|activities_required|engagement_type_not_canonical):\s*(.+)$/i, (m) => `${m[2].trim().replace(/^./, (c) => c.toUpperCase())}.`],
];

export function describeAnnualPlanRefusal(raw?: string | null): string {
  const message = (raw ?? '').trim();
  if (!message) return 'The plan could not be saved. Please try again.';
  for (const [re, out] of REFUSALS) {
    const m = message.match(re);
    if (m) return typeof out === 'string' ? out : out(m);
  }
  const plain = message.match(/^[a-z_]+:\s*(.+)$/);
  if (plain) return plain[1].charAt(0).toUpperCase() + plain[1].slice(1) + (/[.!?]$/.test(plain[1]) ? '' : '.');
  return message;
}
