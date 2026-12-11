import { isApplicantEditable, normalizeApplicationStatus } from '@/lib/applicationStatus';

type ApplicationActionRecord = {
  applicant_id: string;
  status?: string | null;
  submitted_at?: string | null;
};

/** Presentation mirrors existing owner-only commands; the server remains authoritative. */
export function applicantApplicationActions(app: ApplicationActionRecord, userId?: string) {
  const ownsApplication = !!userId && app.applicant_id === userId;
  const status = normalizeApplicationStatus(app.status);
  const edit = ownsApplication && isApplicantEditable(app);
  return {
    edit,
    requestEdit: ownsApplication && !edit && (
      ['submitted', 'under_review', 'review', 'pending_review'].includes(status)
      || (status === 'in_progress' && !!app.submitted_at)
    ),
    cancel: ownsApplication && ['draft', 'in_progress', 'resubmission_requested', 'query_raised', 'submitted'].includes(status),
  };
}