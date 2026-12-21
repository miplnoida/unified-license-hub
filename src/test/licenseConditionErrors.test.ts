import { describe, expect, it } from 'vitest';
import { licenseConditionErrorMessage } from '@/lib/licenseConditionErrors';

describe('licence condition refusals are explained', () => {
  it('explains a satisfied decision refused for missing evidence', () => {
    expect(licenseConditionErrorMessage(
      { message: 'BLOCKED', details: 'No evidence has been submitted for this condition.' }, 'Review failed',
    )).toBe('This condition cannot be marked satisfied yet. No evidence has been submitted for this condition.');
  });
  it('never shows a bare code for an unauthorised user', () => {
    expect(licenseConditionErrorMessage({ message: 'FORBIDDEN' }, 'Submission failed')).toContain('not authorised');
  });
  it('keeps an unknown server sentence and falls back when there is none', () => {
    expect(licenseConditionErrorMessage({ message: 'Connection lost' }, 'Review failed')).toBe('Connection lost');
    expect(licenseConditionErrorMessage(null, 'Review failed')).toBe('Review failed');
  });
});
