import { describe, expect, it, vi } from 'vitest';

vi.mock('@/integrations/supabase/client', () => ({ supabase: {} }));

import { applicantApplicationStage, applicantStatusLabel, staffStatusLabel } from '@/lib/applicantApplicationStage';
import { applicantCompletionLabel } from '@/lib/applicantApplicationActions';

const at = '2026-12-14T06:45:07Z';

describe('applicant application stage', () => {
  it('reads a paid application that was never submitted as awaiting submission, not as submitted', () => {
    const stage = applicantApplicationStage({ status: 'in_progress', submitted_at: null }, true);
    expect(stage).toMatchObject({ step: 0, label: 'Awaiting Submission', awaitingSubmission: true });
    expect(stage.hint).toMatch(/has not been submitted yet/);
  });

  it('keeps an unpaid unsubmitted application at Draft / In Progress', () => {
    expect(applicantApplicationStage({ status: 'draft' }, false)).toMatchObject({ step: 0, label: 'Draft' });
    expect(applicantApplicationStage({ status: 'in_progress' }, false)).toMatchObject({ step: 0, label: 'In Progress' });
    expect(applicantApplicationStage({ status: 'in_progress' }, undefined).awaitingSubmission).toBe(false);
  });

  it('follows the timeline once submitted', () => {
    expect(applicantApplicationStage({ status: 'submitted', submitted_at: at }, true)).toMatchObject({ step: 1, label: 'Submitted' });
    expect(applicantApplicationStage({ status: 'in_progress', submitted_at: at }, true)).toMatchObject({ step: 2, label: 'Under Review' });
    expect(applicantApplicationStage({ status: 'under_review', submitted_at: at })).toMatchObject({ step: 2 });
  });

  it('places every returned-for-correction status on More Info Requested', () => {
    for (const status of ['returned', 'query_raised', 'info_requested', 'resubmission_requested', 'resubmission_required', 'returned_for_correction']) {
      expect(applicantApplicationStage({ status, submitted_at: at }).step).toBe(3);
    }
  });

  it('ends on the decision with the real outcome name', () => {
    expect(applicantApplicationStage({ status: 'approved', submitted_at: at })).toMatchObject({ step: 5, label: 'Approved', outcome: 'approved' });
    expect(applicantStatusLabel({ status: 'withdrawn' })).toBe('Withdrawn');
    expect(applicantApplicationStage({ status: 'rejected' }).outcome).toBe('closed');
  });

  it('tells staff when an in-progress application is still with the applicant', () => {
    expect(staffStatusLabel({ status: 'in_progress', submitted_at: null })).toBe('In Progress (Not Submitted)');
    expect(staffStatusLabel({ status: 'in_progress', submitted_at: at })).toBe('In Progress');
    expect(staffStatusLabel({ status: 'submitted', submitted_at: at })).toBe('Submitted');
  });

  it('names the remaining action Submit Application once payment is recorded', () => {
    expect(applicantCompletionLabel({ can_edit: false, can_cancel: false, can_complete: true, payment_locked: true })).toBe('Submit Application');
    expect(applicantCompletionLabel({ can_edit: false, can_cancel: false, can_complete: true, payment_locked: false })).toBe('Complete payment / Submit');
    expect(applicantCompletionLabel({ can_edit: true, can_cancel: false, can_complete: true, payment_locked: true, correction: true })).toBe('Complete payment / Submit');
  });
});
