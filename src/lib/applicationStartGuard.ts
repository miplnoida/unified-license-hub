/**
 * Reads the server's answer (`apply_application_guard`) when an applicant picks a sector,
 * sub-sector and category on New Application. The server decides whether an application for
 * that selection already exists; this only names what the screen does with the answer, so a
 * second application is never created next to one still in progress.
 */
export interface ApplicationGuardAnswer {
  action?: string;
  application_id?: string;
  message?: string;
  code?: string;
}

export type ApplicationStartDecision =
  | 'proceed'               // nothing in the way, or the applicant is already inside that same application
  | 'existing_in_progress'  // an unfinished application exists for this selection: warn, do not create
  | 'pending_payment'
  | 'blocked'
  | 'check_failed';

export const EXISTING_APPLICATION_TITLE = 'Application already in progress';
export const EXISTING_APPLICATION_MESSAGE =
  'An application for this sector, sub-sector and category is already in progress. Please complete that application instead of starting a new one.';

export function applicationStartDecision(
  guard: ApplicationGuardAnswer | null | undefined,
  currentApplicationId: string | null | undefined,
  checkFailed = false,
): ApplicationStartDecision {
  const action = guard?.action;
  if (!action) return checkFailed ? 'check_failed' : 'proceed';
  if (action === 'continue_draft' && guard?.application_id) {
    return guard.application_id === currentApplicationId ? 'proceed' : 'existing_in_progress';
  }
  if (action === 'redirect_payment' && guard?.application_id) return 'pending_payment';
  if (action === 'block') return 'blocked';
  return 'proceed';
}

/** Statuses in which the applicant still has the application to finish (not yet with the regulator). */
export const UNFINISHED_APPLICATION_STATUSES = [
  'draft', 'in_progress', 'resubmission_requested', 'resubmission_required',
  'query_raised', 'returned_for_correction', 'info_requested',
] as const;

export interface OwnApplicationSummary {
  id: string;
  status?: string | null;
  sector_id?: string | null;
  sub_sector_id?: string | null;
  category_id?: string | null;
  service_id?: string | null;
}

export interface ApplicationSelection {
  sectorId: string | null | undefined;
  subSectorId: string | null | undefined;
  categoryId: string | null | undefined;
}

const same = (a: string | null | undefined, b: string | null | undefined) => (a || '') === (b || '');

/**
 * The applicant's own unfinished application for exactly this sector, sub-sector and category,
 * other than the one already open. Screen check only: the server still decides what may be filed.
 */
export function findUnfinishedApplication(
  rows: OwnApplicationSummary[] | null | undefined,
  selection: ApplicationSelection,
  currentApplicationId: string | null | undefined,
): OwnApplicationSummary | null {
  if (!selection.sectorId) return null;
  const open = UNFINISHED_APPLICATION_STATUSES as readonly string[];
  return (rows || []).find(row =>
    row.id !== currentApplicationId
    && open.includes(String(row.status || '').toLowerCase())
    && !row.service_id // post-licence requests follow their own rule
    && same(row.sector_id, selection.sectorId)
    && same(row.sub_sector_id, selection.subSectorId)
    && same(row.category_id, selection.categoryId),
  ) ?? null;
}
