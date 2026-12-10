import { describe, expect, it } from 'vitest';
import { classifyPaymentIssues, parsePaymentListView, paymentAwaitsVerification } from '@/lib/paymentIssues';

const base = { id: 'p1', application_id: 'a1', amount: 50, currency: 'XCD', status: 'pending_verification', payment_channel: 'offline', transaction_ref: null };
const codes = (...args: Parameters<typeof classifyPaymentIssues>) => classifyPaymentIssues(...args).map((i) => i.code);

describe('payment issue labels', () => {
  it('gives no label when the amount matches the fee, a proof is attached and nothing else matches', () => {
    expect(codes(base, { feeDue: 50, feeCurrency: 'XCD', proofCount: 1, siblings: [base] })).toEqual([]);
  });

  it('labels a payment below the fee due as a partial payment and states both amounts', () => {
    const [issue] = classifyPaymentIssues({ ...base, amount: 30 }, { feeDue: 50, feeCurrency: 'XCD', proofCount: 1 });
    expect(issue.code).toBe('partial_payment');
    expect(issue.detail).toBe('Paid XCD 30.00 of XCD 50.00 due.');
  });

  it('labels a payment above the fee due as differing from the fee due', () => {
    expect(codes({ ...base, amount: 75 }, { feeDue: 50, feeCurrency: 'XCD', proofCount: 1 })).toEqual(['amount_differs']);
  });

  it('does not compare amounts when the fee is unknown or in another currency', () => {
    expect(codes({ ...base, amount: 30 }, { feeDue: null, proofCount: 1 })).toEqual([]);
    expect(codes({ ...base, amount: 30 }, { feeDue: 50, feeCurrency: 'USD', proofCount: 1 })).toEqual([]);
  });

  it('flags a possible duplicate for the same amount on the same application', () => {
    const other = { ...base, id: 'p2' };
    expect(codes(base, { feeDue: 50, proofCount: 1, siblings: [base, other] })).toEqual(['possible_duplicate']);
  });

  it('flags a possible duplicate for the same reference on another application', () => {
    const mine = { ...base, transaction_ref: 'TT-9981' };
    const other = { ...base, id: 'p2', application_id: 'a2', amount: 10, transaction_ref: ' tt-9981 ' };
    expect(codes(mine, { feeDue: 50, proofCount: 1, siblings: [other] })).toEqual(['possible_duplicate']);
  });

  it('ignores cancelled or failed payments when looking for duplicates', () => {
    const other = { ...base, id: 'p2', status: 'cancelled' };
    expect(codes(base, { feeDue: 50, proofCount: 1, siblings: [other] })).toEqual([]);
  });

  it('labels a failed payment as failed only', () => {
    expect(codes({ ...base, status: 'failed', amount: 5 }, { feeDue: 50, proofCount: 0, siblings: [{ ...base, id: 'p2' }] })).toEqual(['failed']);
  });

  it('flags an offline payment with no proof, but not when the count is unknown or the payment is online', () => {
    expect(codes(base, { feeDue: 50, proofCount: 0 })).toEqual(['no_proof']);
    expect(codes(base, { feeDue: 50, proofCount: null })).toEqual([]);
    expect(codes({ ...base, payment_channel: 'online' }, { feeDue: 50, proofCount: 0 })).toEqual([]);
  });

  it('treats a declared offline payment as awaiting verification and a completed one as not', () => {
    expect(paymentAwaitsVerification({ status: 'pending_verification' })).toBe(true);
    expect(paymentAwaitsVerification({ status: 'initiated', payment_channel: 'offline', verification_status: 'pending' })).toBe(true);
    expect(paymentAwaitsVerification({ status: 'completed', payment_channel: 'offline', verification_status: 'verified' })).toBe(false);
    expect(paymentAwaitsVerification({ status: 'cancelled', payment_channel: 'offline', verification_status: 'pending' })).toBe(false);
  });

  it('falls back to all payments for an unknown list view', () => {
    expect(parsePaymentListView('attention')).toBe('attention');
    expect(parsePaymentListView('awaiting')).toBe('awaiting');
    expect(parsePaymentListView('anything')).toBe('all');
    expect(parsePaymentListView(null)).toBe('all');
  });
});
