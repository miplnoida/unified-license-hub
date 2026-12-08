/**
 * What the applicant's payment step shows and whether it lets the application
 * be submitted. The server summary (`payment_state`) decides everything; this
 * module only maps it to a screen state, so the wizard never infers payment
 * from raw payment rows.
 */

export interface PaymentAttemptSummary {
  id: string;
  mode?: string | null;
  status?: string | null;
  amount?: number | string | null;
  currency?: string | null;
  offline_method?: string | null;
  reference?: string | null;
  bank_name?: string | null;
  payment_date?: string | null;
  proof_count?: number | null;
  finance_status?: string | null;
}

export interface PaymentStateSummary {
  ok?: boolean;
  outstanding?: number | string | null;
  online?: { available?: boolean; reason?: string | null } | null;
  new_attempt_blocked?: string | null;
  submission_eligible?: boolean;
  attempt?: PaymentAttemptSummary | null;
}

export type PaymentStepView =
  | 'not_required'
  | 'unavailable'
  | 'choose'
  | 'proof_required'
  | 'awaiting_finance'
  | 'paid'
  | 'under_reconciliation'
  | 'online_in_progress';

export interface PaymentStepDecision {
  view: PaymentStepView;
  /** True only when the server says the payment requirement for submission is met. */
  canSubmit: boolean;
  onlineOffered: boolean;
  offlineOffered: boolean;
}

const BLOCK_VIEW: Record<string, PaymentStepView> = {
  ALREADY_PAID: 'paid',
  AWAITING_FINANCE: 'awaiting_finance',
  PROOF_REQUIRED: 'proof_required',
  UNDER_RECONCILIATION: 'under_reconciliation',
  ONLINE_IN_PROGRESS: 'online_in_progress',
};

export function resolvePaymentStep(input: {
  feeAmount: number;
  state: PaymentStateSummary | null | undefined;
  /** Whether this screen can actually start an online checkout. */
  onlineCheckoutConnected?: boolean;
}): PaymentStepDecision {
  const none = { onlineOffered: false, offlineOffered: false };
  if (!(input.feeAmount > 0)) return { view: 'not_required', canSubmit: true, ...none };

  const state = input.state;
  // A summary that could not be read is never treated as "nothing to pay".
  if (!state || state.ok !== true) return { view: 'unavailable', canSubmit: false, ...none };

  const canSubmit = state.submission_eligible === true;
  const blocked = state.new_attempt_blocked ? BLOCK_VIEW[state.new_attempt_blocked] : undefined;
  if (blocked) return { view: blocked, canSubmit, ...none };

  // An unfinished row left by the retired "Pay Now" button is not an attempt in
  // progress: the server reports no block for it, so the choice is offered again.
  return {
    view: 'choose',
    canSubmit,
    onlineOffered: state.online?.available === true && input.onlineCheckoutConnected === true,
    offlineOffered: true,
  };
}
