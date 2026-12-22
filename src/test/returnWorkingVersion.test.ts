import { describe, expect, it } from 'vitest';
import { newestWorkingVersion, originalReturnDeadline } from '@/lib/returns/submittedAnswers';

describe('return amendment working version', () => {
  it('opens the new draft above an earlier accepted version without changing the history', () => {
    const versions = [{version_number: 3, status: 'ACCEPTED'}, {version_number: 1, status: 'SUPERSEDED'}, {version_number: 4, status: 'DRAFT'}];
    expect(newestWorkingVersion(versions)).toEqual({version_number: 4, status: 'DRAFT'});
    expect(versions[0].status).toBe('ACCEPTED');
  });
  it('keeps the original deadline after an extension is granted', () => {
    expect(originalReturnDeadline(['2027-01-05', '2026-12-22'], '2027-01-05')).toBe('2026-12-22');
  });
  it('uses the period deadline when there has been no extension', () => {
    expect(originalReturnDeadline([], '2026-12-22')).toBe('2026-12-22');
  });
});
