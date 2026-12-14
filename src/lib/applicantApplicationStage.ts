import {
  APPLICANT_CORRECTION_STATUSES,
  getApplicationStatusLabel,
  normalizeApplicationStatus,
} from '@/lib/applicationStatus';

/** The journey shown to applicants, in order. One list for every screen. */
export const APPLICANT_TIMELINE_STEPS = [
  { key: 'draft', label: 'Draft' },
  { key: 'submitted', label: 'Submitted' },
  { key: 'under_review', label: 'Under Review' },
  { key: 'info_requested', label: 'More Info Requested' },
  { key: 'resubmitted', label: 'Resubmitted' },
  { key: 'decision', label: 'Decision' },
] as const;

export const AWAITING_SUBMISSION_LABEL = 'Awaiting Submission';
export const AWAITING_SUBMISSION_HINT =
  'Payment is recorded, but this application has not been submitted yet. Submit it to send it for review.';
export const NOT_SUBMITTED_STAFF_LABEL = 'In Progress (Not Submitted)';

type StageApp = { status?: string | null; submitted_at?: string | null } | null | undefined;

export interface ApplicantStage {
  /** Index into APPLICANT_TIMELINE_STEPS. */
  step: number;
  label: string;
  outcome?: 'approved' | 'closed';
  /** Paid (or payment declared) but the final submit has not happened. */
  awaitingSubmission: boolean;
  hint?: string;
}

const UNSUBMITTED = ['draft', 'in_progress', 'pending_payment'];
const REVIEW = ['under_review', 'in_review', 'review', 'pending_review'];
const CLOSED = ['rejected', 'cancelled', 'withdrawn'];

/**
 * The one applicant-facing reading of an application's stage. The stored status
 * `in_progress` means both "still being prepared" and "moving through review";
 * the submission time separates them. `paymentLocked` is the server's answer
 * (`application_applicant_action_states`), never derived here.
 */
export function applicantApplicationStage(app: StageApp, paymentLocked?: boolean | null): ApplicantStage {
  const s = normalizeApplicationStatus(app?.status);
  const submitted = !!app?.submitted_at;
  if (s === 'approved') return { step: 5, label: getApplicationStatusLabel(s), outcome: 'approved', awaitingSubmission: false };
  if (CLOSED.includes(s)) return { step: 5, label: getApplicationStatusLabel(s), outcome: 'closed', awaitingSubmission: false };
  if (APPLICANT_CORRECTION_STATUSES.includes(s)) return { step: 3, label: getApplicationStatusLabel(s), awaitingSubmission: false };
  if (s === 'resubmitted') return { step: 4, label: 'Resubmitted', awaitingSubmission: false };
  if (REVIEW.includes(s)) return { step: 2, label: 'Under Review', awaitingSubmission: false };
  if (s === 'submitted') return { step: 1, label: 'Submitted', awaitingSubmission: false };
  if (UNSUBMITTED.includes(s) && submitted) {
    return s === 'draft'
      ? { step: 1, label: 'Submitted', awaitingSubmission: false }
      : { step: 2, label: 'Under Review', awaitingSubmission: false };
  }
  if (UNSUBMITTED.includes(s) && paymentLocked === true) {
    return { step: 0, label: AWAITING_SUBMISSION_LABEL, awaitingSubmission: true, hint: AWAITING_SUBMISSION_HINT };
  }
  return { step: 0, label: getApplicationStatusLabel(s), awaitingSubmission: false };
}

/** Status text for the applicant's own lists, cards and detail page. */
export function applicantStatusLabel(app: StageApp, paymentLocked?: boolean | null) {
  return applicantApplicationStage(app, paymentLocked).label;
}

/** Staff lists: an application still with the applicant is never read as received. */
export function staffStatusLabel(app: StageApp) {
  const s = normalizeApplicationStatus(app?.status);
  if (s === 'in_progress' && !app?.submitted_at) return NOT_SUBMITTED_STAFF_LABEL;
  return getApplicationStatusLabel(s);
}
