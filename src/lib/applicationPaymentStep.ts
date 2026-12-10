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

/** Server block codes that mean a payment has already been made or declared. */
const PAYMENT_MADE_BLOCKS = new Set(['ALREADY_PAID', 'AWAITING_FINANCE', 'UNDER_RECONCILIATION']);

/** True when the server reports a payment already made or declared for the application. */
export function paymentAlreadyMade(state: PaymentStateSummary | null | undefined): boolean {
  if (!state || state.ok !== true) return false;
  return !!state.new_attempt_blocked && PAYMENT_MADE_BLOCKS.has(state.new_attempt_blocked);
}

/** The part of the saved application draft that records the applicant's review confirmation. */
export interface ReviewConfirmationRecord {
  review_confirmed_at?: string | null;
  review_reconfirm_required?: boolean | null;
  completed_steps?: unknown;
}

/**
 * Whether the applicant has already accepted the review declaration.
 * The declaration is asked once per application: it is remembered with the
 * application, and a payment (which can only follow review) also proves it.
 * Answers changed after confirming require the declaration once more.
 */
export function isReviewConfirmed(input: {
  draft: ReviewConfirmationRecord | null | undefined;
  paymentMade: boolean;
  /** Same-tab fallback while the saved draft is still loading. */
  sessionFlag?: boolean;
}): boolean {
  const draft = input.draft || {};
  if (draft.review_reconfirm_required === true) return false;
  if (typeof draft.review_confirmed_at === 'string' && draft.review_confirmed_at.length > 0) return true;
  if (Array.isArray(draft.completed_steps) && draft.completed_steps.includes('review')) return true;
  if (input.paymentMade) return true;
  return input.sessionFlag === true;
}

/** Draft fields written when the applicant accepts the declaration. */
export function reviewConfirmedPatch(now: Date = new Date()) {
  return { review_confirmed_at: now.toISOString(), review_reconfirm_required: false };
}

/** Draft fields written when answers change after the declaration was accepted. */
export function reviewClearedPatch() {
  return { review_confirmed_at: null, review_reconfirm_required: true };
}

/**
 * The fields a step change saves with the application. The server keeps every
 * field a save does not mention, so a step change never carries the declaration
 * unless the caller hands it in `extra` - an automatic step save can therefore
 * never undo an acceptance or a required re-acceptance.
 */
export function wizardStepSave(input: {
  step: string;
  completedSteps: string[];
  lastActiveFormTemplateId: string | null;
  extra?: Record<string, unknown> | null;
  now?: Date;
}): Record<string, unknown> {
  return {
    wizard_step: input.step,
    completed_steps: input.completedSteps,
    last_active_form_template_id: input.lastActiveFormTemplateId,
    wizard_updated_at: (input.now ?? new Date()).toISOString(),
    ...(input.extra || {}),
  };
}

/** Label of the button that leaves the Review page. */
export function reviewForwardLabel(paymentSettledOrDeclared: boolean): string {
  return paymentSettledOrDeclared ? 'Continue to Submit' : 'Continue to Payment';
}

/**
 * Title and subtitle of the applicant's payment page. Once a payment is made or
 * declared (and the server lets the application be submitted) the page is the
 * submission page; an abandoned attempt never changes it.
 */
export function paymentPageHeading(input: {
  decision: PaymentStepDecision;
  /** A settled payment is already recorded for the application. */
  settled: boolean;
  /** The fee that must be paid is not configured, so nothing can be submitted. */
  feeMissing?: boolean;
}): { title: string; description: string; submitReady: boolean } {
  const payment = (description: string) => ({ title: 'Application Payment', description, submitReady: false });
  const submit = (description: string) => ({ title: 'Submit Application', description, submitReady: true });
  if (input.feeMissing) return payment('The fee for this application is not configured yet.');
  const { view, canSubmit } = input.decision;
  if (view === 'not_required') return submit('No payment is required. You can submit your application now.');
  if (input.settled || (view === 'paid' && canSubmit)) {
    return submit('Payment has been received. You can submit your application now.');
  }
  if (view === 'awaiting_finance' && canSubmit) {
    return submit('Your payment has been declared and is awaiting Finance verification. You can submit your application now.');
  }
  if (view === 'proof_required') return payment('Attach proof of payment to finish your offline payment.');
  if (view === 'unavailable') return payment('Payment status could not be read.');
  if (view === 'choose') return payment('Complete payment to proceed with submission.');
  return payment('This payment must be resolved before the application can be submitted.');
}

function normalizeAnswer(value: unknown): unknown {
  if (value === undefined || value === null || value === '') return undefined;
  if (Array.isArray(value)) {
    const items = value.map(normalizeAnswer);
    return items.length === 0 ? undefined : items.map((item) => (item === undefined ? null : item));
  }
  if (typeof value === 'object') {
    const out: Record<string, unknown> = {};
    Object.keys(value as Record<string, unknown>).sort().forEach((key) => {
      const normalized = normalizeAnswer((value as Record<string, unknown>)[key]);
      if (normalized !== undefined) out[key] = normalized;
    });
    return Object.keys(out).length === 0 ? undefined : out;
  }
  return value;
}

/** True when a form's answers differ in content (empty values and key order are ignored). */
export function answersChanged(
  previous: Record<string, unknown> | null | undefined,
  next: Record<string, unknown> | null | undefined,
): boolean {
  return JSON.stringify(normalizeAnswer(previous ?? {}) ?? {}) !== JSON.stringify(normalizeAnswer(next ?? {}) ?? {});
}
