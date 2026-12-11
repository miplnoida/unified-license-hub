import { describe, expect, it } from 'vitest';
import { applicantApplicationActions } from '@/lib/applicantApplicationActions';

const record = (status: string, submitted_at: string | null = null) => ({ applicant_id: 'owner', status, submitted_at });

describe('applicant application actions', () => {
  it.each(['draft', 'in_progress', 'resubmission_requested', 'query_raised'])('allows owner editing and cancellation for %s', status => {
    expect(applicantApplicationActions(record(status), 'owner')).toEqual({ edit: true, requestEdit: false, cancel: true });
  });
  it.each(['submitted', 'in_progress'])('offers an edit request and cancellation for submitted %s', status => {
    expect(applicantApplicationActions(record(status, '2026-12-11T07:00:00Z'), 'owner')).toEqual({ edit: false, requestEdit: true, cancel: true });
  });
  it.each(['approved', 'rejected', 'cancelled', 'withdrawn'])('does not reopen terminal %s records', status => {
    expect(applicantApplicationActions(record(status), 'owner')).toEqual({ edit: false, requestEdit: false, cancel: false });
  });
  it('does not offer actions to another user or a signed-out visitor', () => {
    for (const userId of ['other', undefined]) {
      expect(applicantApplicationActions(record('draft'), userId)).toEqual({ edit: false, requestEdit: false, cancel: false });
    }
  });
  it('does not offer cancellation for statuses the cancellation command refuses', () => {
    expect(applicantApplicationActions(record('under_review', '2026-12-11T07:00:00Z'), 'owner')).toEqual({ edit: false, requestEdit: true, cancel: false });
  });
});