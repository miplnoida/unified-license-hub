import { type ApplicationActionState } from '@/lib/applicationActionPolicy';
import { normalizeApplicationStatus } from '@/lib/applicationStatus';

type ApplicationActionRecord = {
  applicant_id: string;
  status?: string | null;
  submitted_at?: string | null;
};

const UNSUBMITTED_APPLICATION_STATUSES = ['draft', 'in_progress', 'pending_payment'];

/** A submitted application keeps its receipts elsewhere, but no longer offers the payment-list shortcut. */
export function applicationHasBeenSubmitted(app: Pick<ApplicationActionRecord, 'status' | 'submitted_at'>) {
  if (app.submitted_at) return true;
  return !UNSUBMITTED_APPLICATION_STATUSES.includes(normalizeApplicationStatus(app.status));
}

export const COMPLETE_PAYMENT_LABEL = 'Complete payment / Submit';
export const SUBMIT_APPLICATION_LABEL = 'Submit Application';

/** Once payment is recorded only the final submit is left, so the action says so. */
export function applicantCompletionLabel(state?: ApplicationActionState) {
  return state?.payment_locked === true && state?.correction !== true ? SUBMIT_APPLICATION_LABEL : COMPLETE_PAYMENT_LABEL;
}

/** Presentation mirrors existing owner-only commands; the server remains authoritative. */
export function applicantApplicationActions(app: ApplicationActionRecord, userId?: string, state?: ApplicationActionState) {
  const ownsApplication = !!userId && app.applicant_id === userId;
  return {
    edit: ownsApplication && state?.can_edit === true,
    requestEdit: false,
    cancel: ownsApplication && state?.can_cancel === true,
  };
}