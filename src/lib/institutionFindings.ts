/** Institution-side wording and next step for a corrective action on an issued finding. */
export const INSTITUTION_ACTION_STATUS: Record<string, string> = {
  OPEN: 'Action plan required',
  ACTION_PLAN_SUBMITTED: 'Action plan sent - awaiting review',
  UNDER_REVIEW: 'Action plan under review',
  ACCEPTED: 'Action plan accepted',
  IMPLEMENTING: 'Evidence required',
  EVIDENCE_SUBMITTED: 'Evidence sent - awaiting review',
  VALIDATION: 'Being verified by the regulator',
  EFFECTIVE: 'Verified',
  PARTIALLY_EFFECTIVE: 'Partly verified',
  INEFFECTIVE: 'Not accepted - further work required',
  CLOSED: 'Closed',
  REOPENED: 'Reopened',
};

export interface InstitutionStep { toStatus: string; openLabel: string; buttonLabel: string; fieldLabel: string }

/** The only two steps an institution may take; every other step belongs to the regulator. */
export function institutionNextStep(status: string): InstitutionStep | null {
  if (status === 'OPEN') {
    return { toStatus: 'ACTION_PLAN_SUBMITTED', openLabel: 'Submit action plan for', buttonLabel: 'Submit action plan', fieldLabel: 'Your action plan' };
  }
  if (status === 'IMPLEMENTING') {
    return { toStatus: 'EVIDENCE_SUBMITTED', openLabel: 'Submit evidence for', buttonLabel: 'Submit evidence', fieldLabel: 'What was done' };
  }
  return null;
}

export function institutionFindingError(message: string | null | undefined): string {
  const m = String(message ?? '');
  if (m.includes('not_authorized')) return 'You cannot respond to this corrective action. It is not addressed to your institution, or this step belongs to the regulator.';
  if (m.includes('response_required')) return 'Write a response of at least 10 characters.';
  if (m.includes('evidence_required')) return 'Attach at least one supporting document.';
  if (m.includes('transition_not_permitted')) return 'This corrective action has moved on. Refresh the page to see its current step.';
  return 'Your response could not be sent. Please try again.';
}
