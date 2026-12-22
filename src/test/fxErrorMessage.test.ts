import { describe, it, expect } from 'vitest';
import { fxErrorMessage } from '@/pages/settings/CurrencySettings';

describe('exchange-rate refusals are explained in plain words', () => {
  it('tells the proposer that a different officer must approve', () => {
    expect(fxErrorMessage({ message: 'FX_MAKER_CHECKER' }, 'x')).toMatch(/different officer/);
  });
  it('explains a rate for a regulator outside the officer’s assignment', () => {
    expect(fxErrorMessage({ message: 'FX_FORBIDDEN' }, 'x')).toMatch(/cannot set exchange rates for this regulator/);
  });
  it('refuses the same currency on both sides, a non-positive rate and a reversed date range', () => {
    expect(fxErrorMessage({ message: 'FX_SAME_CURRENCY' }, 'x')).toBe('Choose two different currencies.');
    expect(fxErrorMessage({ message: 'FX_RATE_INVALID' }, 'x')).toBe('Enter a rate greater than 0.');
    expect(fxErrorMessage({ message: 'FX_EFFECTIVE_RANGE_INVALID' }, 'x')).toMatch(/end date cannot be before/);
  });
  it('falls back for anything it does not recognise', () => {
    expect(fxErrorMessage({ message: 'something else' }, 'Could not propose the rate.')).toBe('Could not propose the rate.');
  });
});
