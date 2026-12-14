import { describe, it, expect } from 'vitest';
import { requiredTableError, seriesStarterRows, tableAnswerError } from './tableAnswers';

describe('mandatory table rows', () => {
  const cols = ['name', 'address'];
  it('refuses a mandatory table whose only rows are blank', () => {
    expect(requiredTableError('Branch / service point details', [{}], cols)).toMatch(/is required/);
    expect(requiredTableError('Branch / service point details', [{ name: '  ', address: '' }], cols)).toMatch(/is required/);
  });
  it('guides completion of blank rows without row numbers', () => {
    expect(requiredTableError('Branches', [{ name: 'Castries' }, {}], cols)).toBe('Branches: complete or remove any blank rows');
  });
  it('accepts rows that hold a value', () => {
    expect(requiredTableError('Branches', [{ name: 'Castries', address: '' }], cols)).toBeNull();
  });
  it.each([undefined, null, '', {}, [], [{}]])('rejects an absent or blank mandatory table: %j', value => {
    expect(requiredTableError('Board of directors', value, cols)).not.toBeNull();
    expect(requiredTableError('Senior management', value, cols)).not.toBeNull();
  });
});

describe('three-year projection tables', () => {
  const cols = [
    { id: 'y', label: 'Year', type: 'select', options: ['Year 1', 'Year 2', 'Year 3'] },
    { id: 'm', label: 'Members', type: 'number' },
    { id: 'a', label: 'Total assets', type: 'number' },
  ];
  const L = 'Three-year financial projections (XCD)';
  const full = (y: string) => ({ y, m: '120', a: '5000' });
  it('refuses Next when only Year 1 is completed', () => {
    expect(tableAnswerError(L, [full('Year 1')], cols, true)).toMatch(/Year 2 and Year 3 are missing/);
    expect(tableAnswerError(L, [full('Year 1'), { y: 'Year 2' }, { y: 'Year 3' }], cols, true)).toBe(`${L}: enter Members and Total assets for Year 2`);
  });
  it('refuses a missing value in any year', () => {
    expect(tableAnswerError(L, [{ y: 'Year 1', a: '5000' }, full('Year 2'), full('Year 3')], cols, true)).toBe(`${L}: enter Members for Year 1`);
  });
  it('refuses the same year twice and untouched starter rows', () => {
    expect(tableAnswerError(L, [full('Year 1'), full('Year 1'), full('Year 3')], cols, true)).toMatch(/Year 1 is entered more than once/);
    expect(tableAnswerError(L, seriesStarterRows(cols), cols, true)).toMatch(/is required/);
    expect(tableAnswerError(L, undefined, cols, true)).toMatch(/is required/);
  });
  it('accepts all three years fully completed, in any order', () => {
    expect(tableAnswerError(L, [full('Year 3'), full('Year 1'), full('Year 2')], cols, true)).toBeNull();
  });
  it('leaves ordinary choice tables on the existing rule', () => {
    const plain = [{ id: 'r', label: 'Role', type: 'select', options: ['Director', 'Officer'] }, { id: 'n', label: 'Name', type: 'text' }];
    expect(seriesStarterRows(plain)).toBeNull();
    expect(tableAnswerError('Board', [{ r: 'Director', n: 'Asha Rao' }], plain, true)).toBeNull();
  });
});
