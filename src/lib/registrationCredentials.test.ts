import { describe, it, expect } from 'vitest';
import { sanitizePhoneInput, phoneError, passwordError, resolvePhoneCountry } from './registrationCredentials';

describe('registration telephone', () => {
  it('caps India at ten national digits and validates the selected country', () => {
    expect(sanitizePhoneInput('9876543210999', 'IN')).toBe('9876543210');
    expect(sanitizePhoneInput('+919876543210999', 'IN')).toBe('+919876543210');
    expect(phoneError('9876543210', 'IN')).toBeNull();
    expect(phoneError('98765432109', 'IN')).not.toBeNull();
    expect(phoneError('987654321', 'IN')).not.toBeNull();
  });
  it('caps Saint Lucia at ten national digits, not fifteen', () => {
    expect(sanitizePhoneInput('+17584521234999', 'LC')).toBe('+17584521234');
    expect(phoneError('+17584521234', 'LC')).toBeNull();
    expect(phoneError('+175845212345', 'LC')).not.toBeNull();
  });
  it('revalidates country changes and refuses mismatched country codes', () => {
    expect(phoneError('+919876543210', 'IN')).toBeNull();
    expect(phoneError('+919876543210', 'US')).not.toBeNull();
    expect(phoneError('+12425551234', 'LC')).not.toBeNull();
    expect(resolvePhoneCountry('IN', '+17584521234')).toBe('IN');
  });
  it('uses country metadata rather than assuming every country has ten digits', () => {
    expect(phoneError('+442079460958', 'GB')).toBeNull();
    expect(phoneError('+4420794609589', 'GB')).not.toBeNull();
    expect(phoneError('612345678', 'ES')).toBeNull();
    expect(sanitizePhoneInput('6123456789', 'ES')).toBe('612345678');
  });
  it('accepts only telephone characters while typing', () => {
    expect(sanitizePhoneInput('abc+1 (758) 45x2-1234')).toBe('+1 (758) 452-1234');
    expect(sanitizePhoneInput('12+34')).toBe('1234');
  });
  it('stops at 15 digits', () => {
    expect(sanitizePhoneInput('4016598356985986598').replace(/\D/g, '')).toHaveLength(15);
  });
  it('requires ten digits after the +1 code', () => {
    expect(phoneError('+1 (758) 452-1234')).toBeNull();
    expect(phoneError('+1 758 452 12345')).not.toBeNull();
    expect(phoneError('+1 758 452')).not.toBeNull();
  });
  it('requires 7 to 15 digits otherwise', () => {
    expect(phoneError('12345')).not.toBeNull();
    expect(phoneError('+44 20 7946 0958')).toBeNull();
  });
});

describe('registration password', () => {
  it('already refuses whitespace-only passwords even when they are long enough', () => {
    expect(passwordError('        ')).not.toBeNull();
    expect(passwordError('                ')).not.toBeNull();
  });
  it('refuses a single character', () => {
    expect(passwordError('a')).not.toBeNull();
  });
  it('refuses a password missing a rule and accepts one that meets all', () => {
    expect(passwordError('longenough1!')).not.toBeNull();
    expect(passwordError('Harbour#2026')).toBeNull();
  });
});
