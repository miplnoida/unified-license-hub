/**
 * Next steps offered on a supervisory plan record, by plan status. These only
 * decide which buttons are shown; `supervisory_plan_decision` decides whether
 * the caller may take the step (authority, separation of duties, state).
 */
export interface PlanDecision {
  decision: 'submit_for_review' | 'approve' | 'return' | 'activate' | 'complete' | 'cancel';
  label: string;
  done: string;
  reasonRequired: boolean;
  primary?: boolean;
}

const SUBMIT: PlanDecision = { decision: 'submit_for_review', label: 'Submit for review', done: 'Plan submitted for review', reasonRequired: false, primary: true };
const APPROVE: PlanDecision = { decision: 'approve', label: 'Approve plan', done: 'Plan approved', reasonRequired: false, primary: true };
const RETURN: PlanDecision = { decision: 'return', label: 'Return to draft', done: 'Plan returned to draft', reasonRequired: true };
const ACTIVATE: PlanDecision = { decision: 'activate', label: 'Start plan', done: 'Plan started', reasonRequired: false, primary: true };
const COMPLETE: PlanDecision = { decision: 'complete', label: 'Mark plan completed', done: 'Plan completed', reasonRequired: true, primary: true };
const CANCEL: PlanDecision = { decision: 'cancel', label: 'Cancel plan', done: 'Plan cancelled', reasonRequired: true };

export function planDecisionsFor(status?: string | null): PlanDecision[] {
  switch ((status ?? '').toUpperCase()) {
    case 'DRAFT': return [SUBMIT, CANCEL];
    case 'SUBMITTED': return [APPROVE, RETURN, CANCEL];
    case 'APPROVED': return [ACTIVATE, CANCEL];
    case 'ACTIVE': return [COMPLETE, CANCEL];
    default: return [];
  }
}

export function describePlanDecisionRefusal(raw?: string | null): string {
  const message = (raw ?? '').trim();
  if (!message) return 'The plan could not be updated. Please try again.';
  if (/separation|self[_ -]?approv|same (person|user|officer)|maker|four[_ -]?eyes|own plan|prepared or submitted/i.test(message)) {
    return 'A plan must be approved by a different person from the one who prepared or submitted it.';
  }
  if (/forbidden|not[_ ]authori[sz]ed|permission|insufficient|42501/i.test(message)) {
    return 'You do not have permission to take this step on the plan.';
  }
  const openWork = message.match(/plan_has_open_work:\s*(.+)$/i);
  if (openWork) {
    return `This plan cannot be completed yet: ${openWork[1].trim()}. Close or cancel the examinations and finish the assessments first.`;
  }
  if (/objective_required/i.test(message)) return 'The supervisory objective must be recorded before this step.';
  if (/scope|out[_ ]of[_ ]/i.test(message)) return 'This plan is outside your supervisory responsibilities.';
  if (/transition_not_permitted|invalid[_ ]transition|not allowed from|illegal|cannot move|unsupported/i.test(message)) {
    return 'This step is not available for the plan in its current status. Refresh the page to see the latest status.';
  }
  return message;
}
