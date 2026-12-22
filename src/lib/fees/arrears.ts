import { supabase } from '@/integrations/supabase/client';

/**
 * Read-only unpaid-fees report (`fee_arrears_report`). Every balance, age and
 * total is worked out by the server from the ledger; this module only names
 * the age bands and checks statement lines before they are sent.
 */

export type AgeBucket = 'CURRENT' | 'D1_30' | 'D31_60' | 'D61_90' | 'D90_PLUS';

export const AGE_BUCKETS: { key: AgeBucket; field: 'current' | 'd1_30' | 'd31_60' | 'd61_90' | 'd90_plus'; label: string }[] = [
  { key: 'CURRENT', field: 'current', label: 'Not overdue' },
  { key: 'D1_30', field: 'd1_30', label: '1–30 days' },
  { key: 'D31_60', field: 'd31_60', label: '31–60 days' },
  { key: 'D61_90', field: 'd61_90', label: '61–90 days' },
  { key: 'D90_PLUS', field: 'd90_plus', label: 'Over 90 days' },
];

export const ageBucketLabel = (bucket: unknown): string =>
  AGE_BUCKETS.find((b) => b.key === bucket)?.label ?? 'Not recorded';

export interface ArrearsRow {
  assessment_id: string;
  assessment_number: string;
  application_id: string;
  application_number: string | null;
  application_status: string | null;
  request_kind: string | null;
  regulator_name: string | null;
  party_name: string;
  currency: string;
  assessed_total: number;
  outstanding: number;
  awaiting_finance: number;
  assessed_at: string;
  due_date: string;
  days_overdue: number;
  bucket: AgeBucket;
}

export interface ArrearsCurrencyTotal {
  currency: string;
  assessments: number;
  outstanding: number;
  current: number;
  d1_30: number;
  d31_60: number;
  d61_90: number;
  d90_plus: number;
}

export interface ArrearsPartyBalance {
  party_name: string;
  regulator_name: string | null;
  currency: string;
  assessments: number;
  outstanding: number;
  oldest_days_overdue: number;
}

export interface CollectionsRow {
  regulator_name: string;
  currency: string;
  allocations: number;
  collected: number;
  /** Money paid back out of those payments, in the same currency. */
  refunded?: number;
  net_collected?: number;
  base_currency: string | null;
  reporting_currency: string | null;
  base_amount: number;
  reporting_amount: number;
  unconverted_allocations: number;
}

export interface ArrearsReport {
  as_of: string;
  generated_at: string;
  row_count: number;
  excluded_closed: number;
  rows: ArrearsRow[];
  totals_by_currency: ArrearsCurrencyTotal[];
  balances_by_party: ArrearsPartyBalance[];
  collections: CollectionsRow[];
}

const ISO_DATE = /^\d{4}-\d{2}-\d{2}$/;

/** A real calendar date written yyyy-mm-dd. */
export const isIsoDate = (value: string): boolean => {
  if (!ISO_DATE.test(value)) return false;
  const d = new Date(`${value}T00:00:00Z`);
  return !Number.isNaN(d.getTime()) && d.toISOString().slice(0, 10) === value;
};

/** Message for the "as at" date, or null when it can be sent. Blank means today. */
export const asOfDateError = (value: string, today: string): string | null => {
  const v = value.trim();
  if (!v) return null;
  if (!isIsoDate(v)) return 'Enter the date as yyyy-mm-dd.';
  if (v > today) return 'The date cannot be in the future.';
  return null;
};

export async function fetchFeeArrearsReport(regulatorId: string | null, asOf: string | null): Promise<ArrearsReport> {
  const { data, error } = await (supabase as any).rpc('fee_arrears_report', {
    _regulator_id: regulatorId, _as_of: asOf,
  });
  if (error) throw new Error(error.message);
  const r = data as ArrearsReport | null;
  // A broken answer is shown as unavailable, never as "nothing owed".
  if (!r || !Array.isArray(r.rows) || !Array.isArray(r.totals_by_currency) || !Array.isArray(r.collections)) {
    throw new Error('FEE_MALFORMED_STATE: unpaid fees report');
  }
  return r;
}

/* ------------------------------------------------------------ statement lines */

export interface StatementLine {
  reference: string;
  amount: string;
  currency: string;
  value_date: string;
}

export const emptyStatementLine = (currency = ''): StatementLine => ({
  reference: '', amount: '', currency, value_date: '',
});

/** One message per line that cannot be sent (null when the line is complete). */
export const statementLineError = (line: StatementLine, today: string): string | null => {
  if (!line.reference.replace(/[^a-zA-Z0-9]/g, '')) return 'Enter the bank or provider reference.';
  if (!/^\d+(\.\d{1,2})?$/.test(line.amount.trim()) || Number(line.amount) <= 0) {
    return 'Enter an amount above zero, with no more than two decimals.';
  }
  if (!/^[A-Za-z]{3}$/.test(line.currency.trim())) return 'Choose the currency.';
  const d = line.value_date.trim();
  if (d && !isIsoDate(d)) return 'Enter the date as yyyy-mm-dd.';
  if (d && d > today) return 'The date cannot be in the future.';
  return null;
};

export const statementLinesPayload = (lines: StatementLine[]) =>
  lines.map((l) => ({
    reference: l.reference.trim(),
    amount: Number(l.amount),
    currency: l.currency.trim().toUpperCase(),
    ...(l.value_date.trim() ? { value_date: l.value_date.trim() } : {}),
  }));

const EXCEPTION_LABELS: Record<string, string> = {
  NO_MATCHING_PAYMENT: 'No payment with this reference',
  AMOUNT_MISMATCH: 'Amount differs from the recorded payment',
  CURRENCY_MISMATCH: 'Currency differs from the recorded payment',
  DUPLICATE_STATEMENT_LINE: 'Reference repeated in this statement',
  ALREADY_RECONCILED: 'Payment already matched to an earlier statement',
  PAYMENT_NOT_ACTIVE: 'Payment was cancelled or never completed',
};

export const reconciliationExceptionLabel = (code: unknown): string =>
  (typeof code === 'string' && EXCEPTION_LABELS[code]) || (code ? String(code) : '—');

const STATUS_LABELS: Record<string, string> = {
  MATCHED: 'Matched', UNMATCHED: 'Unmatched', EXCEPTION: 'Needs review', RESOLVED: 'Resolved',
  PENDING: 'Pending', APPROVED: 'Approved', REJECTED: 'Rejected',
  pending: 'Pending', approved: 'Approved – awaiting payout', rejected: 'Rejected', executed: 'Paid out',
};

export const financeStatusLabel = (status: unknown): string =>
  (typeof status === 'string' && STATUS_LABELS[status]) || (status ? String(status) : '—');

export const STATEMENT_SOURCES = [
  { value: 'BANK_STATEMENT', label: 'Bank statement' },
  { value: 'PAYMENT_PROVIDER', label: 'Payment provider report' },
  { value: 'MANUAL', label: 'Manual list' },
] as const;
