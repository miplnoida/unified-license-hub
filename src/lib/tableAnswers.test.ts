import { describe, it, expect } from 'vitest';
import { requiredTableError } from './tableAnswers';

describe('mandatory table rows', () => {
  const cols = ['name', 'address'];
  it('refuses a mandatory table whose only rows are blank', () => {
    expect(requiredTableError('Branch / service point details', [{}], cols)).toMatch(/is required/);
    expect(requiredTableError('Branch / service point details', [{ name: '  ', address: '' }], cols)).toMatch(/is required/);
  });
  it('names a blank row left among filled rows', () => {
    expect(requiredTableError('Branches', [{ name: 'Castries' }, {}], cols)).toBe('Branches: row 2 is blank — fill it in or remove it');
  });
  it('accepts rows that hold a value', () => {
    expect(requiredTableError('Branches', [{ name: 'Castries', address: '' }], cols)).toBeNull();
  });
  it.each([undefined, null, '', {}, [], [{}]])('rejects an absent or blank mandatory table: %j', value => {
    expect(requiredTableError('Board of directors', value, cols)).not.toBeNull();
    expect(requiredTableError('Senior management', value, cols)).not.toBeNull();
  });
});
