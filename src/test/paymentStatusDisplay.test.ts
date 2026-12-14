import { describe, expect, it } from 'vitest';
import { paymentAwaitingFinance, paymentStatusText } from '@/lib/paymentStatusDisplay';

describe('payment status wording', () => {
  it('shows a readable label instead of the stored code', () => {
    expect(paymentStatusText('pending_verification')).toBe('Awaiting Finance verification');
    expect(paymentStatusText('completed')).toBe('Paid');
    expect(paymentStatusText('not_received')).toBe('Not received');
    expect(paymentStatusText(null)).toBe('Unknown');
  });

  it('recognises a declared offline payment that Finance has not decided', () => {
    expect(paymentAwaitingFinance({ status: 'pending_verification' })).toBe(true);
    expect(paymentAwaitingFinance({ status: 'pending', payment_channel: 'offline', verification_status: 'pending' })).toBe(true);
    expect(paymentAwaitingFinance({ status: 'completed', payment_channel: 'offline', verification_status: 'pending' })).toBe(false);
    expect(paymentAwaitingFinance({ status: 'pending', payment_channel: 'online' })).toBe(false);
    expect(paymentAwaitingFinance(null)).toBe(false);
  });
});
