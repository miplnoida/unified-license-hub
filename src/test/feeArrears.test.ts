import { describe, expect, it } from 'vitest';
import {
  ageBucketLabel, asOfDateError, reconciliationExceptionLabel, statementLineError, statementLinesPayload,
} from '@/lib/fees/arrears';
import { feeErrorMessage } from '@/lib/fees/assessmentClient';

const TODAY = '2026-12-22';
const line = (o: Partial<{ reference: string; amount: string; currency: string; value_date: string }> = {}) => ({
  reference: 'QAB1-APP-20261222-R1', amount: '10.00', currency: 'XCD', value_date: '2026-12-22', ...o,
});

describe('statement lines', () => {
  it('accepts a complete line and one without a date', () => {
    expect(statementLineError(line(), TODAY)).toBeNull();
    expect(statementLineError(line({ value_date: '' }), TODAY)).toBeNull();
  });
  it('refuses a missing reference, a zero or malformed amount, a missing currency and a bad or future date', () => {
    expect(statementLineError(line({ reference: ' - ' }), TODAY)).toMatch(/reference/);
    expect(statementLineError(line({ amount: '0' }), TODAY)).toMatch(/amount/);
    expect(statementLineError(line({ amount: '-5' }), TODAY)).toMatch(/amount/);
    expect(statementLineError(line({ amount: '10.005' }), TODAY)).toMatch(/amount/);
    expect(statementLineError(line({ currency: '' }), TODAY)).toMatch(/currency/);
    expect(statementLineError(line({ value_date: '22/12/2026' }), TODAY)).toMatch(/yyyy-mm-dd/);
    expect(statementLineError(line({ value_date: '2026-02-30' }), TODAY)).toMatch(/yyyy-mm-dd/);
    expect(statementLineError(line({ value_date: '2026-12-23' }), TODAY)).toMatch(/future/);
  });
  it('sends numbers and upper-case currency, and leaves out a blank date', () => {
    expect(statementLinesPayload([line({ currency: 'xcd', value_date: '' })])).toEqual([
      { reference: 'QAB1-APP-20261222-R1', amount: 10, currency: 'XCD' },
    ]);
  });
});

describe('unpaid fees view', () => {
  it('names each age band', () => {
    expect(ageBucketLabel('CURRENT')).toBe('Not overdue');
    expect(ageBucketLabel('D1_30')).toBe('1–30 days');
    expect(ageBucketLabel('D90_PLUS')).toBe('Over 90 days');
    expect(ageBucketLabel('SOMETHING')).toBe('Not recorded');
  });
  it('accepts today or earlier and refuses a future or malformed date', () => {
    expect(asOfDateError('', TODAY)).toBeNull();
    expect(asOfDateError('2026-12-22', TODAY)).toBeNull();
    expect(asOfDateError('2026-12-23', TODAY)).toMatch(/future/);
    expect(asOfDateError('12-22-2026', TODAY)).toMatch(/yyyy-mm-dd/);
  });
});

describe('plain refusals', () => {
  it('explains a duplicate line, a repeated statement and a self-decision', () => {
    expect(reconciliationExceptionLabel('DUPLICATE_STATEMENT_LINE')).toBe('Reference repeated in this statement');
    expect(feeErrorMessage(new Error('STATEMENT_ALREADY_INGESTED'))).toMatch(/already been loaded/);
    expect(feeErrorMessage(new Error('MAKER_CHECKER'))).toMatch(/another fee officer/);
    expect(feeErrorMessage(new Error('INVALID_ITEM_AMOUNT line 2'))).toMatch(/^Line 2: /);
    expect(feeErrorMessage(new Error('FEE_FORBIDDEN'))).toMatch(/outside your assignment/);
  });
});
