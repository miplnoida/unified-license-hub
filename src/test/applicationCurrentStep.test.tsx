import { describe, expect, it } from 'vitest';
import { applicationCanViewReview, applicationShouldLeaveStaffTab, applicationReviewUnavailableMessage } from '@/lib/applicationViewMode';

describe('internal-only Current Step', () => {
  it.each(['admin', 'super_admin', 'licensing_officer', 'supervisor'])('%s has a discoverable tab even without available actions', () => {
    expect(applicationCanViewReview(true)).toBe(true);
  });
  it.each(['applicant', 'pre_licensee', 'licensee_primary', 'licensee_secondary'])('%s never has a staff tab', () => {
    expect(applicationCanViewReview(false)).toBe(false);
    expect(applicationShouldLeaveStaffTab('workflow', false, false, false)).toBe(true);
  });
  it.each([[true, true], [true, false], [false, true]])('preserves deep links during loading: portal=%s audience=%s', (portalLoading, audienceLoading) => {
    expect(applicationShouldLeaveStaffTab('workflow', false, portalLoading, audienceLoading)).toBe(false);
  });
  it('preserves the staff tab after audience resolution and leaves other external tabs alone', () => {
    expect(applicationShouldLeaveStaffTab('workflow', true, false, false)).toBe(false);
    expect(applicationShouldLeaveStaffTab('forms', false, false, false)).toBe(false);
  });
  it.each(['draft', 'in_progress'])('does not offer review for unsubmitted %s', status => {
    expect(applicationReviewUnavailableMessage(status, null)).toContain('has not been submitted');
    expect(applicationReviewUnavailableMessage(status, '2026-12-18T07:00:00Z')).not.toContain('has not been submitted');
  });
  it.each(['approved', 'rejected', 'withdrawn', 'cancelled'])('keeps %s closed', status => {
    expect(applicationReviewUnavailableMessage(status, '2026-12-18T07:00:00Z')).toContain('is closed');
  });
});