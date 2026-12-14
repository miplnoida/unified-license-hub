/** Wording for a payment's status on screen. Display only: it decides nothing about the payment. */

export interface PaymentStatusFacts {
  status?: string | null;
  payment_channel?: string | null;
  verification_status?: string | null;
}

const PAID = ['completed', 'success', 'paid'];

/** An offline payment the payer has declared and Finance has not yet decided. */
export function paymentAwaitingFinance(p: PaymentStatusFacts | null | undefined): boolean {
  if (!p) return false;
  const status = (p.status || '').toLowerCase();
  if (PAID.includes(status) || status === 'verified') return false;
  if (status === 'pending_verification') return true;
  return p.payment_channel === 'offline' && (p.verification_status || '').toLowerCase() === 'pending';
}

/** Readable status label; never shows a stored code such as "pending_verification". */
export function paymentStatusText(status?: string | null): string {
  const s = (status || '').toLowerCase().trim();
  if (!s) return 'Unknown';
  if (PAID.includes(s)) return 'Paid';
  if (s === 'pending_verification') return 'Awaiting Finance verification';
  if (['pending', 'processing', 'initiated'].includes(s)) return 'Pending';
  const words = s.replace(/_/g, ' ');
  return words.charAt(0).toUpperCase() + words.slice(1);
}

export const PAYMENT_AWAITING_FINANCE_NOTICE =
  'Your payment has been recorded and is waiting for the Finance team to verify it. ' +
  'You do not need to do anything further; you will be notified once it has been verified.';

/** Shown to staff: saving a remark does not decide the payment. */
export const PAYMENT_STAFF_VERIFY_NOTICE =
  'This payment is still waiting for verification. Adding a remark does not verify it: ' +
  'use the Verify button at the bottom of this window, and the applicant will then see it as Paid.';
