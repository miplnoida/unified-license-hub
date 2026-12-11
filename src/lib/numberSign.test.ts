import { describe, it, expect } from 'vitest';
import { allowsNegativeNumber, negativeNumberError, identifierSignError, stripLeadingMinus, blockSignKeys, pastedSignRefused } from './numberSign';

describe('number sign rules', () => {
  it('refuses a negative count such as number of members', () => {
    const f = { type: 'number', label: 'Current / founding number of members', validation: { min: 0 } };
    expect(allowsNegativeNumber(f)).toBe(false);
    expect(negativeNumberError(f, -989898)).toBe('Negative values are not allowed');
    expect(negativeNumberError(f, '-5')).not.toBeNull();
    expect(negativeNumberError(f, 0)).toBeNull();
    expect(negativeNumberError(f, 12)).toBeNull();
  });
  it('refuses negatives on whole-number fields with no configured limits', () => {
    expect(negativeNumberError({ type: 'number', label: 'Number of branches' }, -1)).not.toBeNull();
  });
  it('keeps signed financial figures working', () => {
    expect(negativeNumberError({ type: 'number', label: 'Net Profit / (Loss) (JMD)' }, -500)).toBeNull();
    expect(negativeNumberError({ type: 'decimal', label: 'Retained earnings' }, -500)).toBeNull();
    expect(negativeNumberError({ type: 'number', label: 'Count', validation: { min: -10 } }, -5)).toBeNull();
  });
  it('lets the form designer decide explicitly', () => {
    expect(negativeNumberError({ type: 'decimal', label: 'Share capital', validation: { allowNegative: false } }, -1)).not.toBeNull();
    expect(negativeNumberError({ type: 'number', label: 'Members', validation: { allowNegative: true } }, -1)).toBeNull();
  });
  it('refuses a registration number that starts with a minus sign', () => {
    const f = { type: 'text', label: 'Registration Number' };
    expect(identifierSignError(f, '-12345')).not.toBeNull();
    expect(identifierSignError(f, '2020-12345')).toBeNull();
    expect(identifierSignError({ type: 'text', label: 'Business description' }, '-note')).toBeNull();
    expect(stripLeadingMinus('--123-4')).toBe('123-4');
  });
});

describe('sign keys in number inputs', () => {
  const pressed = (key: string, allowNegative: boolean) => {
    let blocked = false;
    blockSignKeys(allowNegative)({ key, preventDefault: () => { blocked = true; } });
    return blocked;
  };
  it('never accepts the plus sign', () => {
    expect(pressed('+', false)).toBe(true);
    expect(pressed('+', true)).toBe(true);
  });
  it('accepts the minus sign only where negatives are allowed', () => {
    expect(pressed('-', false)).toBe(true);
    expect(pressed('-', true)).toBe(false);
  });
  it('leaves digits alone', () => {
    expect(pressed('7', false)).toBe(false);
  });
  it('refuses pasted signs by the same rule', () => {
    expect(pastedSignRefused('+25', true)).toBe(true);
    expect(pastedSignRefused('-25', false)).toBe(true);
    expect(pastedSignRefused('-25', true)).toBe(false);
    expect(pastedSignRefused('25', false)).toBe(false);
  });
});
