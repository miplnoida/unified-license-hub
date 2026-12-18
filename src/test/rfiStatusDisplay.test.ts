import { describe, expect, it } from 'vitest';
import { rfiAnsweredByResubmission, rfiBadgeStatuses, rfiItemDisplay } from '@/lib/rfiStatusDisplay';

describe('RFI status after the applicant resubmits', () => {
  it('does not show an unanswered item as pending once the request is responded', () => {
    expect(rfiItemDisplay('responded', { response_status: 'pending', responses: [] }).label).toBe('addressed in resubmission');
  });
  it('keeps pending while the request is still open', () => {
    expect(rfiItemDisplay('open', { response_status: 'pending' }).label).toBe('pending');
  });
  it('keeps an individually answered item as responded', () => {
    expect(rfiItemDisplay('responded', { response_status: 'responded' }).label).toBe('responded');
  });
  it('shows unanswered items of a closed request as closed', () => {
    expect(rfiItemDisplay('closed', { response_status: 'skipped' }).label).toBe('closed');
  });
  it('recognises a request answered by resubmission', () => {
    expect(rfiAnsweredByResubmission('responded', [{ response_status: 'pending' }])).toBe(true);
    expect(rfiAnsweredByResubmission('responded', [{ response_status: 'responded' }])).toBe(false);
    expect(rfiAnsweredByResubmission('open', [{ response_status: 'pending' }])).toBe(false);
  });
  it('stops counting a responded request for the applicant but keeps it for staff', () => {
    expect(rfiBadgeStatuses(false)).toEqual(['open']);
    expect(rfiBadgeStatuses(true)).toEqual(['open', 'responded']);
  });
});
