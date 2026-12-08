import { describe, it, expect } from 'vitest';
import { sanitizePhoneInput, phoneError, passwordError } from './registrationCredentials';

describe('registration telephone', () => {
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
  it('refuses a single character', () => {
    expect(passwordError('a')).not.toBeNull();
  });
  it('refuses a password missing a rule and accepts one that meets all', () => {
    expect(passwordError('longenough1!')).not.toBeNull();
    expect(passwordError('Harbour#2026')).toBeNull();
  });
});
