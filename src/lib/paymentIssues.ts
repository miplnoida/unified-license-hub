/**
 * Works out what a Finance reviewer should look at on a payment.
 * Labels are information only: they never decide, block or change a
 * verification — the server routine still decides who may verify what.
 */
export type PaymentIssueCode =
  | 'failed'
  | 'partial_payment'
  | 'amount_differs'
  | 'possible_duplicate'
  | 'no_proof';

export interface PaymentIssue {
  code: PaymentIssueCode;
  label: string;
  detail: string;
}

export interface PaymentIssueInput {
  id: string;
  application_id?: string | null;
  amount: number | string | null;
  currency?: string | null;
  status?: string | null;
  payment_channel?: string | null;
  transaction_ref?: string | null;
}

export interface PaymentIssueContext {
  /** Fee assessed for the application; null when it is not known. */
  feeDue?: number | null;
  /** Currency of the assessed fee; amounts are compared only in the same currency. */
  feeCurrency?: string | null;
  /** Every payment the reviewer can see (the payment itself may be included). */
  siblings?: PaymentIssueInput[];
  /** Supporting documents attached; null when the count could not be read. */
  proofCount?: number | null;
  formatMoney?: (amount: number, currency: string | null | undefined) => string;
}

export const PAYMENT_ISSUE_LABELS: Record<PaymentIssueCode, string> = {
  failed: 'Failed',
  partial_payment: 'Partial payment',
  amount_differs: 'Amount differs from fee due',
  possible_duplicate: 'Possible duplicate',
  no_proof: 'No proof attached',
};

const DEAD_STATUSES = ['failed', 'rejected', 'cancelled', 'canceled', 'refunded'];
const FAILED_STATUSES = ['failed', 'rejected'];
const AWAITING_STATUSES = ['pending_verification', 'awaiting_verification'];

const norm = (v?: string | null) => (v || '').trim().toLowerCase();
const cents = (v: number | string | null | undefined) => Math.round(Number(v ?? 0) * 100);
const defaultMoney = (amount: number, currency?: string | null) =>
  `${currency ? `${currency} ` : ''}${amount.toFixed(2)}`;

export function classifyPaymentIssues(payment: PaymentIssueInput, ctx: PaymentIssueContext = {}): PaymentIssue[] {
  const money = ctx.formatMoney ?? defaultMoney;
  const make = (code: PaymentIssueCode, detail: string): PaymentIssue => ({ code, label: PAYMENT_ISSUE_LABELS[code], detail });
  const status = norm(payment.status);

  if (FAILED_STATUSES.includes(status)) {
    return [make('failed', 'This payment did not complete.')];
  }
  // Cancelled or refunded payments need no review label.
  if (DEAD_STATUSES.includes(status)) return [];

  const issues: PaymentIssue[] = [];
  const paid = cents(payment.amount);

  const feeKnown = ctx.feeDue !== null && ctx.feeDue !== undefined && Number.isFinite(Number(ctx.feeDue));
  const sameCurrency = !ctx.feeCurrency || !payment.currency || norm(ctx.feeCurrency) === norm(payment.currency);
  if (feeKnown && sameCurrency) {
    const due = cents(ctx.feeDue);
    if (paid < due) {
      issues.push(make('partial_payment', `Paid ${money(paid / 100, payment.currency)} of ${money(due / 100, payment.currency)} due.`));
    } else if (paid > due) {
      issues.push(make('amount_differs', `Paid ${money(paid / 100, payment.currency)}; fee due is ${money(due / 100, payment.currency)}.`));
    }
  }

  const ref = norm(payment.transaction_ref);
  const duplicate = (ctx.siblings || []).some((other) => {
    if (other.id === payment.id || DEAD_STATUSES.includes(norm(other.status))) return false;
    if (ref && norm(other.transaction_ref) === ref) return true;
    return !!payment.application_id
      && other.application_id === payment.application_id
      && cents(other.amount) === paid
      && norm(other.currency) === norm(payment.currency);
  });
  if (duplicate) {
    issues.push(make('possible_duplicate', 'Another payment has the same reference, or the same amount for this application.'));
  }

  if (norm(payment.payment_channel) === 'offline' && ctx.proofCount === 0) {
    issues.push(make('no_proof', 'No supporting document is attached to this offline payment.'));
  }

  return issues;
}

export function paymentAwaitsVerification(payment: { status?: string | null; payment_channel?: string | null; verification_status?: string | null }): boolean {
  return AWAITING_STATUSES.includes(norm(payment.status))
    || (norm(payment.payment_channel) === 'offline' && norm(payment.verification_status) === 'pending'
        && !DEAD_STATUSES.includes(norm(payment.status)));
}

export type PaymentListView = 'all' | 'attention' | 'awaiting';
export function parsePaymentListView(value: string | null | undefined): PaymentListView {
  return value === 'attention' || value === 'awaiting' ? value : 'all';
}
