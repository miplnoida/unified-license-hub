import { describe, expect, it } from 'vitest';
import { PLATFORM_DEFAULT, currencySetupErrorMessage, regulatorCurrencySetupState } from '@/lib/regulatorCurrencySetup';

const REG = '7ddec9a7-2a4d-40ef-a87d-5c1ba7ec3ece';

describe('regulator currency setup', () => {
  it('treats the platform default returned for a regulator as "no setup yet"', () => {
    expect(regulatorCurrencySetupState(REG, { regulator_id: null, base_currency: 'XCD', reporting_currency: 'XCD' }, false))
      .toEqual({ kind: 'missing' });
  });
  it("shows a regulator's own setup", () => {
    expect(regulatorCurrencySetupState(REG, { regulator_id: REG, base_currency: 'XCD', reporting_currency: 'USD' }, false))
      .toEqual({ kind: 'own', base: 'XCD', reporting: 'USD' });
  });
  it('shows the platform default as its own setup', () => {
    expect(regulatorCurrencySetupState(PLATFORM_DEFAULT, { regulator_id: null, base_currency: 'XCD', reporting_currency: 'XCD' }, false).kind)
      .toBe('own');
  });
  it('never offers set-up while the current setup is unread', () => {
    expect(regulatorCurrencySetupState(REG, null, false)).toEqual({ kind: 'unknown' });
    expect(regulatorCurrencySetupState(REG, { regulator_id: null }, true)).toEqual({ kind: 'unknown' });
  });
  it('words refusals plainly', () => {
    expect(currencySetupErrorMessage({ message: 'FX_FORBIDDEN' }, 'x')).toBe('You are not authorised to change the currency setup.');
    expect(currencySetupErrorMessage({ message: 'CURRENCY_INVALID: choose an active base currency' }, 'x')).toBe('Choose an active base currency.');
  });
});
