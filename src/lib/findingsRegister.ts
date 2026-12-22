/** Counting rules for the findings register: what is "open" and what is "overdue". */
export const CLOSED_FINDING_STATUSES = ['CLOSED', 'WITHDRAWN', 'SUPERSEDED'];
export const SETTLED_ACTION_STATUSES = ['EFFECTIVE', 'CLOSED'];

export interface RegisterAction { finding_id: string; status: string; target_date: string | null; escalated_at?: string | null }
export interface RegisterCounts { open: number; overdue: number; escalated: number }

/** Open, overdue and escalated corrective actions per finding. `today` is a yyyy-mm-dd calendar date. */
export function actionCountsByFinding(actions: RegisterAction[], today: string): Map<string, RegisterCounts> {
  const out = new Map<string, RegisterCounts>();
  for (const a of actions) {
    const c = out.get(a.finding_id) ?? { open: 0, overdue: 0, escalated: 0 };
    const settled = SETTLED_ACTION_STATUSES.includes(String(a.status ?? '').toUpperCase());
    if (!settled) {
      c.open += 1;
      if (a.target_date && a.target_date < today) c.overdue += 1;
    }
    if (a.escalated_at) c.escalated += 1;
    out.set(a.finding_id, c);
  }
  return out;
}

export function isOpenFinding(status: string | null | undefined): boolean {
  return !CLOSED_FINDING_STATUSES.includes(String(status ?? '').toUpperCase());
}
