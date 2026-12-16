import { describe, expect, it } from 'vitest';
import {
  ANSWER_UNAVAILABLE, answerText, checkboxAnswer, collectMasterItemIds, isBlankAnswer, masterAnswerText, tableAnswerRows,
} from '@/lib/formAnswerDisplay';

const ITEM = '11111111-1111-4111-8111-111111111111';

describe('read-only answer wording', () => {
  it('treats zero, No and false as answers, never as blanks', () => {
    expect(answerText(0)).toBe('0');
    expect(answerText('0')).toBe('0');
    expect(answerText('No')).toBe('No');
    expect(answerText(false)).toBe('No');
    expect(answerText(true)).toBe('Yes');
    expect(isBlankAnswer(0)).toBe(false);
    expect(isBlankAnswer(false)).toBe(false);
  });

  it('reports nothing entered as no answer', () => {
    for (const blank of [undefined, null, '', '   ', [], {}]) expect(answerText(blank)).toBeNull();
  });

  it('keeps dates as yyyy-mm-dd and lists every selected choice', () => {
    expect(answerText('2010-07-02', { type: 'date' })).toBe('2010-07-02');
    expect(answerText(['Member shares', 'Deposits'])).toBe('Member shares, Deposits');
  });

  it('reads a tick box as Yes or No', () => {
    expect(checkboxAnswer(true)).toBe('Yes');
    expect(checkboxAnswer('true')).toBe('Yes');
    expect(checkboxAnswer('')).toBe('No');
    expect(checkboxAnswer(undefined)).toBe('No');
  });
});

describe('table rows shown read-only', () => {
  const columns = [{ id: 'name', label: 'Full name' }, { id: 'shares', label: 'Shares', type: 'number' }];

  it('keeps every entered row, including rows holding only zero', () => {
    const rows = tableAnswerRows([{ name: 'John Smith', shares: '10' }, { name: '', shares: 0 }, { name: 'David Jones' }], columns);
    expect(rows).toHaveLength(3);
  });

  it('leaves out blank placeholder rows and anything that is not a row', () => {
    expect(tableAnswerRows([{}, { name: '  ' }, null, 'x', { name: 'John Smith' }], columns)).toEqual([{ name: 'John Smith' }]);
    expect(tableAnswerRows(undefined, columns)).toEqual([]);
    expect(tableAnswerRows('3 row(s)', columns)).toEqual([]);
  });

  it('does not count a row that only holds a column the question does not have', () => {
    expect(tableAnswerRows([{ status: 'Active' }], columns)).toEqual([]);
  });
});

describe('answers stored as a list record', () => {
  const field = { type: 'select', fieldName: 'country', optionSource: 'master_data', masterDataTypeCode: 'COUNTRY' };

  it('collects only the ids used by list-backed questions', () => {
    expect(collectMasterItemIds([field, { type: 'text', fieldName: 'name' }], [{ country: ITEM, name: ITEM }])).toEqual([ITEM]);
  });

  it('shows the name, and says so when the name cannot be read', () => {
    expect(masterAnswerText(ITEM, { names: { [ITEM]: 'Saint Lucia' }, loading: false, failed: false })).toBe('Saint Lucia');
    expect(masterAnswerText(ITEM, { names: {}, loading: true, failed: false })).toBe('Loading…');
    expect(masterAnswerText(ITEM, { names: {}, loading: false, failed: true })).toBe(ANSWER_UNAVAILABLE);
    expect(masterAnswerText('', { names: {}, loading: false, failed: false })).toBeNull();
  });
});
