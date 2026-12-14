import { supabase } from '@/integrations/supabase/client';
import { APPLICATION_QUEUE_PENDING_STATUSES } from '@/lib/applicationQueueFilters';

export const APPLICATION_STATUS = {
  DRAFT: 'draft',
  IN_PROGRESS: 'in_progress',
  SUBMITTED: 'submitted',
} as const;

export const APPLICATION_STATUS_LABELS: Record<string, string> = {
  draft: 'Draft',
  in_progress: 'In Progress',
  submitted: 'Submitted',
  under_review: 'Under Review',
  review: 'Review',
  pending_review: 'Pending Review',
  query_raised: 'Query Raised',
  resubmission_requested: 'Resubmission Requested',
  resubmission_required: 'Resubmission Required',
  returned_for_correction: 'Returned for Correction',
  info_requested: 'Information Requested',
  returned: 'Returned for Correction',
  pending_payment: 'Payment Pending',
  approved: 'Approved',
  rejected: 'Rejected',
  cancelled: 'Cancelled',
  withdrawn: 'Withdrawn',
};

export const EDITABLE_APPLICATION_STATUSES = [
  'draft',
  'in_progress',
  'pending_payment',
  'returned',
  'resubmission_requested',
  'resubmission_required',
  'query_raised',
  'returned_for_correction',
  'info_requested',
];

/** Returned to the applicant for correction; mirrors the server's resubmission gate (verify-and-submit). */
export const APPLICANT_CORRECTION_STATUSES = [
  'returned',
  'resubmission_requested',
  'resubmission_required',
  'query_raised',
  'info_requested',
  'returned_for_correction',
];

export function isAwaitingApplicantCorrection(status: string | null | undefined) {
  return APPLICANT_CORRECTION_STATUSES.includes(normalizeApplicationStatus(status));
}

export const SUBMITTED_APPLICATION_STATUSES = [
  ...APPLICATION_QUEUE_PENDING_STATUSES,
];

export const FINAL_APPLICATION_STATUSES = [
  'approved',
  'rejected',
  'cancelled',
  'withdrawn',
];

const TERMINAL_STATUSES = new Set([
  ...SUBMITTED_APPLICATION_STATUSES,
  ...FINAL_APPLICATION_STATUSES,
]);

export function normalizeApplicationStatus(status?: string | null) {
  return String(status || 'draft').trim().toLowerCase();
}

export function isApplicationEditable(status?: string | null) {
  return EDITABLE_APPLICATION_STATUSES.includes(normalizeApplicationStatus(status));
}

export function isApplicationSubmittedLike(status?: string | null) {
  const normalizedStatus = normalizeApplicationStatus(status);
  return SUBMITTED_APPLICATION_STATUSES.some((value) => value === normalizedStatus);
}

export function isApplicationFinal(status?: string | null) {
  return FINAL_APPLICATION_STATUSES.includes(normalizeApplicationStatus(status));
}

export function shouldShowRequestEdit(status?: string | null) {
  return isApplicationSubmittedLike(status);
}

export function shouldMoveDraftToInProgress(status?: string | null) {
  return !status || normalizeApplicationStatus(status) === 'draft';
}

export function isTerminalApplicationStatus(status?: string | null) {
  return TERMINAL_STATUSES.has(normalizeApplicationStatus(status));
}

export function getApplicationStatusLabel(status?: string | null) {
  const normalizedStatus = normalizeApplicationStatus(status);
  return APPLICATION_STATUS_LABELS[normalizedStatus] || normalizedStatus.replace(/_/g, ' ');
}

type AppStatusLike = { status?: string | null; submitted_at?: string | null } | null | undefined;

/**
 * The workflow engine writes `in_progress` both for unsubmitted drafts and for
 * submitted applications moving between review steps. A submission time is
 * what separates them: submitted + in_progress = under regulator review.
 */
export function isUnderRegulatorReview(app: AppStatusLike) {
  if (!app) return false;
  const s = normalizeApplicationStatus(app.status);
  return s === 'submitted' || (s === 'in_progress' && !!app.submitted_at);
}

/** Applicant may edit: editable status and not under regulator review. */
export function isApplicantEditable(app: AppStatusLike) {
  if (!app) return false;
  if (isUnderRegulatorReview(app)) return false;
  return isApplicationEditable(app.status);
}

/** Applicant-facing label; submitted in_progress reads "Under Review". */
export function getApplicationDisplayStatus(app: AppStatusLike) {
  if (!app) return getApplicationStatusLabel('draft');
  const s = normalizeApplicationStatus(app.status);
  if (s === 'in_progress' && app.submitted_at) return APPLICATION_STATUS_LABELS.under_review;
  return getApplicationStatusLabel(s);
}

/**
 * Promote an application from draft → in_progress after the first form save.
 * Never downgrades any other status.
 */
export async function markApplicationInProgressIfDraft(
  applicationId: string | null | undefined,
): Promise<string | null> {
  if (!applicationId) return null;

  const { data, error } = await supabase.rpc('mark_application_in_progress' as any, {
    _application_id: applicationId,
  } as any);

  if (error) {
    console.error('[applicationStatus] markApplicationInProgressIfDraft RPC failed:', error);
    throw error;
  }

  const result = (data || {}) as {
    error?: string;
    code?: string;
    status?: string;
    changed?: boolean;
  };

  if (result.error) {
    const rpcError = new Error(result.error);
    rpcError.name = result.code || 'MARK_APPLICATION_IN_PROGRESS_FAILED';
    console.error('[applicationStatus] markApplicationInProgressIfDraft business error:', result);
    throw rpcError;
  }

  return normalizeApplicationStatus(result.status || APPLICATION_STATUS.DRAFT);
}
