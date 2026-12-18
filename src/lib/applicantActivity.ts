import type { AuditCategory } from '@/lib/auditLabels';

/**
 * Applicant-facing wording for the key steps returned by the
 * `application_applicant_activity` lookup. The lookup never returns officer
 * names, remarks or step names, so nothing here may add them back.
 */
export interface ApplicantActivityRow {
  id: string;
  action: string;
  created_at: string;
  actor_kind: 'applicant' | 'regulator' | 'system' | string;
  review_level: number | null;
}

const LABELS: Record<string, { label: string; category: AuditCategory }> = {
  'application.created': { label: 'Application started', category: 'application' },
  'application.submitted': { label: 'Application submitted', category: 'application' },
  'application.resubmitted': { label: 'Application resubmitted', category: 'application' },
  'application.resubmission_requested': { label: 'Resubmission requested', category: 'application' },
  'application.returned_for_correction': { label: 'Returned for correction', category: 'application' },
  'application.rfi_raised': { label: 'Information requested', category: 'workflow' },
  'application.rfi_responded': { label: 'Information request answered', category: 'workflow' },
  'application.rfi_closed': { label: 'Information request closed', category: 'workflow' },
  'application.info_requested': { label: 'Information requested', category: 'workflow' },
  'application.info_request_resolved': { label: 'Information request resolved', category: 'workflow' },
  'payment.initiated': { label: 'Payment submitted', category: 'payment' },
  'payment.completed': { label: 'Payment verified', category: 'payment' },
  'payment.failed': { label: 'Payment not accepted', category: 'payment' },
  'payment.receipt_generated': { label: 'Payment receipt issued', category: 'payment' },
  'workflow.step_completed': { label: 'Review level approved', category: 'workflow' },
  'application.approved': { label: 'Application approved', category: 'application' },
  'application.rejected': { label: 'Application rejected', category: 'application' },
  'application.cancelled': { label: 'Application cancelled', category: 'application' },
  'application.withdrawn': { label: 'Application withdrawn', category: 'application' },
  'application.reinstated_after_appeal': { label: 'Application reinstated after appeal', category: 'application' },
};

const ACTORS: Record<string, string> = {
  applicant: 'Applicant',
  regulator: 'Regulator',
  system: 'System',
};

export function describeApplicantActivity(row: Pick<ApplicantActivityRow, 'action' | 'actor_kind' | 'review_level'>) {
  const known = LABELS[row.action];
  if (!known) return null;
  const label =
    row.action === 'workflow.step_completed' && row.review_level != null
      ? `Review level ${row.review_level} approved`
      : known.label;
  return { label, category: known.category, actor: ACTORS[row.actor_kind] ?? 'Regulator' };
}
