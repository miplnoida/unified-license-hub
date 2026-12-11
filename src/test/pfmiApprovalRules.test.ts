import { describe, expect, it } from 'vitest';
import {
  isPfmiEditable,
  pfmiNeedsFollowUp,
  pfmiProposedOverall,
  pfmiStatusLabel,
} from '@/lib/prudentialAssessmentRules';
import { paymentOversightErrorMessage } from '@/hooks/usePaymentSystems';

describe('PRU-24 — a PFMI assessment is editable only while in progress', () => {
  it('locks pending and completed assessments', () => {
    expect(isPfmiEditable('in_progress')).toBe(true);
    expect(isPfmiEditable('pending_approval')).toBe(false);
    expect(isPfmiEditable('completed')).toBe(false);
  });
  it('names the three statuses in plain words', () => {
    expect(pfmiStatusLabel('in_progress')).toBe('In progress');
    expect(pfmiStatusLabel('pending_approval')).toBe('Pending approval');
    expect(pfmiStatusLabel('completed')).toBe('Completed');
  });
});

describe('PRU-24 — partly and not observed principles need a follow-up action', () => {
  it('flags only partly observed and not observed', () => {
    expect(pfmiNeedsFollowUp('partly_observed')).toBe(true);
    expect(pfmiNeedsFollowUp('not_observed')).toBe(true);
    expect(pfmiNeedsFollowUp('broadly_observed')).toBe(false);
    expect(pfmiNeedsFollowUp('observed')).toBe(false);
    expect(pfmiNeedsFollowUp('not_applicable')).toBe(false);
    expect(pfmiNeedsFollowUp(null)).toBe(false);
  });
});

describe('PRU-24 — the proposed overall rating is the weakest regulator rating', () => {
  it('ignores not applicable and the operator self-rating', () => {
    expect(pfmiProposedOverall([
      { regulatory_score: 'observed', self_score: 'not_observed' },
      { regulatory_score: 'not_applicable' },
      { regulatory_score: 'broadly_observed' },
    ])).toBe('broadly_observed');
    expect(pfmiProposedOverall([{ regulatory_score: 'observed' }, { regulatory_score: 'partly_observed' }])).toBe('partly_observed');
    expect(pfmiProposedOverall([{ regulatory_score: 'not_observed' }, { regulatory_score: 'partly_observed' }])).toBe('not_observed');
  });
  it('is not available while a principle is unrated', () => {
    expect(pfmiProposedOverall([{ regulatory_score: 'observed' }, { regulatory_score: null }])).toBeNull();
  });
});

describe('PRU-24 — approval refusals are worded plainly', () => {
  it('explains the different-officer rule', () => {
    expect(paymentOversightErrorMessage(new Error('SAME_PERSON: x'))).toMatch(/another officer/);
  });
  it('explains a missing return reason and a wrong status', () => {
    expect(paymentOversightErrorMessage(new Error('return_reason_required'))).toMatch(/at least 10 characters/);
    expect(paymentOversightErrorMessage(new Error('assessment_not_pending_approval'))).toMatch(/not waiting for approval/);
  });
});
