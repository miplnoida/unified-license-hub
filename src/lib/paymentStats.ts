/**
 * Totals for the Payments page cards. Display only: it decides nothing about a payment.
 * Each total is kept per currency (amounts in different currencies are never added
 * together), and a group with nothing in it reads as zero, not as "unavailable".
 */
import { baseCurrency, formatMoney, formatTotalsByCurrency } from '@/lib/money';

interface AmountRow { status?: string | null; amount: unknown; currency?: unknown }

const COLLECTED = ['completed', 'success', 'paid', 'verified'];
/** Started or declared, but not yet settled: includes payments waiting for Finance. */
const PENDING = ['pending', 'pending_verification', 'processing', 'initiated'];
/** Approved for return or already paid out (`executed` is the recorded payout). */
const REFUNDED = ['processed', 'approved', 'executed'];

/** Keeps each amount on one line; a mixed total may only wrap between amounts. */
const unbroken = (text: string) => text.split(' + ').map((part) => part.replace(/ /g, '\u00a0')).join('\u00a0+ ');

function total(rows: AmountRow[], statuses: string[]): string {
  const matching = rows.filter((r) => statuses.includes((r.status || '').toLowerCase()));
  if (matching.length === 0) {
    const base = baseCurrency();
    return base ? unbroken(formatMoney(0, base, { showCode: false })) : '0.00';
  }
  return unbroken(formatTotalsByCurrency(matching, { showCode: false }));
}

export function paymentStats(payments: AmountRow[], refunds: AmountRow[]) {
  return {
    collected: total(payments, COLLECTED),
    pending: total(payments, PENDING),
    refunded: total(refunds, REFUNDED),
  };
}
