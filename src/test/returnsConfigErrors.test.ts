import { describe, expect, it } from 'vitest';
import { returnsConfigErrorMessage } from '@/lib/returnsConfigErrors';

describe('returnsConfigErrorMessage', () => {
  it('explains a duplicate return code without database wording', () => {
    expect(returnsConfigErrorMessage('duplicate key value violates unique constraint "return_definitions_code_key"'))
      .toBe('Another return already uses this code.');
  });
  it('shows the sentence of a coded refusal, without the code', () => {
    expect(returnsConfigErrorMessage('DEFINITION_NO_FORM: assign at least one published return form before activating this return'))
      .toBe('Assign at least one published return form before activating this return.');
  });
  it('keeps a plain server sentence as it is', () => {
    expect(returnsConfigErrorMessage(new Error('Code and name are required'))).toBe('Code and name are required');
  });
  it('falls back when nothing was said', () => {
    expect(returnsConfigErrorMessage(null)).toBe('The change could not be saved.');
  });
});
