import { afterEach, describe, expect, it } from 'vitest';
import { paymentStats as rawStats } from '@/lib/paymentStats';
import { primeConfiguredCurrencies, resetConfiguredCurrencies } from '@/lib/money';

const plain = (t: string) => t.replace(/\u00a0/g, ' ');
const paymentStats = (...args: Parameters<typeof rawStats>) => {
  const s = rawStats(...args);
  return { collected: plain(s.collected), pending: plain(s.pending), refunded: plain(s.refunded) };
};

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

  it('lets a mixed total wrap only between amounts', () => {
    expect(rawStats(payments, []).collected).toBe('USD\u00a020.00\u00a0+ XCD\u00a0150.50');
  });

  it('never adds different currencies together', () => {
    expect(paymentStats(payments, []).collected).not.toContain('170.50');
  });

  it('shows zero in the base currency when nothing matches, and sums refunds', () => {
    primeConfiguredCurrencies({ baseCurrency: 'XCD' });
    expect(paymentStats([], []).collected).toBe('XCD 0.00');
    expect(paymentStats([], [{ status: 'approved', amount: 10, currency: 'XCD' }, { status: 'requested', amount: 7, currency: 'XCD' }]).refunded).toBe('XCD 10.00');
    // A refund recorded as paid out counts; a pending or rejected one does not.
    expect(paymentStats([], [{ status: 'executed', amount: 10, currency: 'XCD' }, { status: 'pending', amount: 4, currency: 'XCD' }, { status: 'rejected', amount: 3, currency: 'XCD' }]).refunded).toBe('XCD 10.00');
  });
});
