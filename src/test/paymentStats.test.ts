import { afterEach, describe, expect, it } from 'vitest';
import { paymentStats } from '@/lib/paymentStats';
import { primeConfiguredCurrencies, resetConfiguredCurrencies } from '@/lib/money';

const payments = [
  { status: 'completed', amount: 100, currency: 'XCD' },
  { status: 'completed', amount: '50.5', currency: 'XCD' },
  { status: 'completed', amount: 20, currency: 'USD' },
  { status: 'pending_verification', amount: 30, currency: 'XCD' },
  { status: 'initiated', amount: 5, currency: 'XCD' },
  { status: 'cancelled', amount: 999, currency: 'XCD' },
];

describe('payment page totals', () => {
  afterEach(() => resetConfiguredCurrencies());

  it('shows amounts even before the base currency is known', () => {
    const s = paymentStats(payments, []);
    expect(s.collected).toBe('USD 20.00 + XCD 150.50');
    expect(s.pending).toBe('XCD 35.00');
    expect(s.refunded).toBe('0.00');
  });

  it('counts payments waiting for Finance as pending and ignores cancelled ones', () => {
    expect(paymentStats(payments, []).pending).toContain('35.00');
    expect(paymentStats(payments, []).collected).not.toContain('999');
  });

  it('never adds different currencies together', () => {
    expect(paymentStats(payments, []).collected).not.toContain('170.50');
  });

  it('shows zero in the base currency when nothing matches, and sums refunds', () => {
    primeConfiguredCurrencies({ baseCurrency: 'XCD' });
    expect(paymentStats([], []).collected).toBe('XCD 0.00');
    expect(paymentStats([], [{ status: 'approved', amount: 10, currency: 'XCD' }, { status: 'requested', amount: 7, currency: 'XCD' }]).refunded).toBe('XCD 10.00');
  });
});
