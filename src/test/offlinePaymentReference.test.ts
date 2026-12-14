import { describe, it, expect } from 'vitest';
import {
  offlineReferenceError as err, normaliseOfflineReference, OFFLINE_REFERENCE_RULES,
} from '@/lib/offlinePaymentReference';

const TRANSFER = 'Please enter a valid bank transaction reference number.';
const CHEQUE = 'Please enter a valid numeric cheque number.';

describe('offline payment reference rules', () => {
  it('has a rule for every offline method', () => {
    expect(Object.keys(OFFLINE_REFERENCE_RULES).sort()).toEqual(
      ['bank_transfer', 'cash', 'cheque', 'demand_draft', 'manager_cheque', 'wire_transfer'],
    );
  });

  it('refuses letters only for a transfer', () => {
    expect(err('bank_transfer', 'ASDFGHJKL')).toBe(TRANSFER);
    expect(err('wire_transfer', 'BNDVDNSFVDBNVFDBGVDFGVDN')).toBe(TRANSFER);
  });

  it('refuses letters in a cheque number', () => {
    expect(err('cheque', 'ABC123')).toBe(CHEQUE);
    expect(err('manager_cheque', 'ABC123')).toMatch(/manager's cheque number/);
    expect(err('demand_draft', '12-3456')).toMatch(/demand draft number/);
  });

  it('refuses symbols, emoji, blanks and inner spaces', () => {
    for (const method of Object.keys(OFFLINE_REFERENCE_RULES)) {
      expect(err(method, '@#$%^&')).not.toBeNull();
      expect(err(method, '   ')).not.toBeNull();
      expect(err(method, '')).not.toBeNull();
      expect(err(method, '1234😀5678')).not.toBeNull();
      expect(err(method, '1234 5678')).not.toBeNull();
    }
  });

  it('refuses references that are too short or too long', () => {
    expect(err('bank_transfer', 'T1234')).toBe(TRANSFER);
    expect(err('bank_transfer', '1'.repeat(17) + '2'.repeat(19))).toBe(TRANSFER);
    expect(err('cheque', '12345')).toBe(CHEQUE);
    expect(err('cheque', '12345678901')).toBe(CHEQUE);
    expect(err('cash', 'R12')).toMatch(/deposit slip/);
  });

  it('refuses placeholder entries', () => {
    expect(err('cheque', '000000')).toBe(CHEQUE);
    expect(err('bank_transfer', 'TEST-123')).toBe(TRANSFER);
    expect(err('bank_transfer', 'XXXXXXXX')).toBe(TRANSFER);
    expect(err('cash', 'NA-0001')).toMatch(/deposit slip/);
  });

  it('accepts a cheque number with leading zeros', () => {
    expect(err('cheque', '000123')).toBeNull();
    expect(err('manager_cheque', '00045678')).toBeNull();
    expect(err('demand_draft', '0098765432')).toBeNull();
  });

  it('accepts well formed transfer and deposit references', () => {
    expect(err('bank_transfer', 'RB-778812')).toBeNull();
    expect(err('bank_transfer', ' FT26348/00912 ')).toBeNull();
    expect(err('wire_transfer', '20261214000345')).toBeNull();
    expect(err('cash', 'DS-004512')).toBeNull();
  });

  it('judges the same entry by the selected method', () => {
    expect(err('bank_transfer', 'RB-778812')).toBeNull();
    expect(err('cheque', 'RB-778812')).toBe(CHEQUE);
  });

  it('compares references the way the server does', () => {
    expect(normaliseOfflineReference('RB-778812')).toBe(normaliseOfflineReference('rb/778812'));
  });
});
