import { describe, expect, it } from 'vitest';
import { applicantApplicationActions, applicationHasBeenSubmitted } from '@/lib/applicantApplicationActions';
import type { ApplicationActionState } from '@/lib/applicationActionPolicy';

const record = (status: string, submitted_at: string | null = null) => ({ applicant_id: 'owner', status, submitted_at });
const state = (can_edit: boolean, can_cancel: boolean, can_complete = false): ApplicationActionState => ({ can_edit, can_cancel, can_complete });

describe('applicant application actions use server authority', () => {
  it.each(['draft', 'in_progress'])('shows owner Edit/Cancel on unpaid unsubmitted %s', status => {
    expect(applicantApplicationActions(record(status), 'owner', state(true, true, true))).toEqual({ edit: true, requestEdit: false, cancel: true });
  });
  it.each(['submitted', 'in_progress', 'pending_verification', 'under_review', 'under_approval', 'approved', 'rejected', 'cancelled', 'withdrawn'])('does not offer restricted %s actions or edit requests', status => {
    expect(applicantApplicationActions(record(status, '2026-12-14T07:00:00Z'), 'owner', state(false, false))).toEqual({ edit: false, requestEdit: false, cancel: false });
  });
  it.each(['returned_for_correction', 'resubmission_requested', 'query_raised'])('allows authorised correction of %s but not cancellation', status => {
    expect(applicantApplicationActions(record(status), 'owner', state(true, false, true))).toEqual({ edit: true, requestEdit: false, cancel: false });
  });
  it('does not infer editability from draft status when paid', () => {
    expect(applicantApplicationActions(record('draft'), 'owner', state(false, false, true))).toEqual({ edit: false, requestEdit: false, cancel: false });
  });
  it('fails closed when payment/authority state is unavailable', () => {
    expect(applicantApplicationActions(record('draft'), 'owner')).toEqual({ edit: false, requestEdit: false, cancel: false });
  });
  it.each(['other', undefined])('never offers owner actions to %s', userId => {
    expect(applicantApplicationActions(record('draft'), userId, state(true, true, true))).toEqual({ edit: false, requestEdit: false, cancel: false });
  });
});

describe('application payment shortcut after submission', () => {
  it.each([
    record('submitted', '2026-12-16T10:00:00Z'),
    record('submitted'),
    record('in_progress', '2026-12-16T10:00:00Z'),
    record('approved'),
  ])('recognises a submitted application from its timestamp or workflow status', app => {
    expect(applicationHasBeenSubmitted(app)).toBe(true);
  });

  it.each(['draft', 'in_progress', 'pending_payment'])('keeps the payment or final-submit action available before %s is submitted', status => {
    expect(applicationHasBeenSubmitted(record(status))).toBe(false);
  });
});
