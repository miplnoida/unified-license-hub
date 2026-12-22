import { describe, expect, it } from 'vitest';
import { returnFilingErrorMessage } from '@/lib/returns/filingErrors';

describe('returnFilingErrorMessage', () => {
  it('explains a missing regulator currency setup without codes or identifiers', () => {
    const m = returnFilingErrorMessage('REGULATOR_MONETARY_CONFIG_MISSING:7ddec9a7-2a4d-40ef-a87d-5c1ba7ec3ece');
    expect(m).toContain('currency setup');
    expect(m).not.toMatch(/7ddec9a7|MONETARY/);
  });
  it('explains missing review steps', () => {
    expect(returnFilingErrorMessage('RETURN_WORKFLOW_NOT_CONFIGURED: No active published Return Workflow matches this return.'))
      .toContain('review steps');
  });
  it('keeps a plain server sentence', () => {
    expect(returnFilingErrorMessage(new Error('The declaration must be accepted before submission')))
      .toBe('The declaration must be accepted before submission');
  });
  it('explains a second extension request while one is awaiting a decision', () => {
    const m = returnFilingErrorMessage('duplicate key value violates unique constraint "return_filing_extensions_one_open"');
    expect(m).toBe('An extension request for this period is already awaiting a decision.');
  });
});
