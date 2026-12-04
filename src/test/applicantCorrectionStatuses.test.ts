import { describe, it, expect } from 'vitest';
import { isAwaitingApplicantCorrection, isApplicantEditable } from '@/lib/applicationStatus';
import { isSelectableClassification } from '@/lib/classificationSelectable';

describe('applicant correction statuses', () => {
  it('treats every returned status the server accepts for resubmission as awaiting correction', () => {
    for (const s of ['resubmission_requested', 'resubmission_required', 'query_raised', 'info_requested', 'returned_for_correction']) {
      expect(isAwaitingApplicantCorrection(s)).toBe(true);
      expect(isApplicantEditable({ status: s, submitted_at: '2026-12-01T00:00:00Z' } as any)).toBe(true);
    }
  });
  it('does not treat submitted or decided applications as awaiting correction', () => {
    for (const s of ['submitted', 'under_review', 'approved', 'rejected', 'draft', 'in_progress']) {
      expect(isAwaitingApplicantCorrection(s)).toBe(false);
    }
  });
});

describe('classification choices for a new application', () => {
  it('offers only active entries', () => {
    expect(isSelectableClassification({ id: 'a', status: 'active' })).toBe(true);
    expect(isSelectableClassification({ id: 'b', status: 'inactive' })).toBe(false);
  });
  it('keeps the value already stored on a resumed draft visible', () => {
    expect(isSelectableClassification({ id: 'b', status: 'inactive' }, 'b')).toBe(true);
  });
});
