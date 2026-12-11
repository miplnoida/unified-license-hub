import { describe, expect, it } from 'vitest';
import {
  assessmentRefusalMessage,
  countPfmiRated,
  institutionRating,
  isPfmiPrincipleRated,
  pfmiRegulatorScore,
} from '@/lib/prudentialAssessmentRules';
import { isAssessmentEditable } from '@/lib/prudentialPhase2';

describe('PRU-10 — a submitted assessment is read-only until it is returned', () => {
  it('is editable only while drafting or after a return', () => {
    expect(isAssessmentEditable('draft')).toBe(true);
    expect(isAssessmentEditable('returned_for_revision')).toBe(true);
    expect(isAssessmentEditable('submitted')).toBe(false);
    expect(isAssessmentEditable('reviewed')).toBe(false);
    expect(isAssessmentEditable('approved')).toBe(false);
    expect(isAssessmentEditable('closed')).toBe(false);
  });
});

describe('PRU-10 — only the regulator\u2019s rating counts as rated', () => {
  it('does not count an operator self-rating', () => {
    expect(isPfmiPrincipleRated({ self_score: 'observed', regulatory_score: null })).toBe(false);
    expect(pfmiRegulatorScore({ self_score: 'observed', regulatory_score: null })).toBeNull();
  });
  it('counts the regulator\u2019s rating', () => {
    expect(isPfmiPrincipleRated({ self_score: null, regulatory_score: 'partly_observed' })).toBe(true);
    expect(pfmiRegulatorScore({ self_score: 'observed', regulatory_score: 'partly_observed' })).toBe('partly_observed');
  });
  it('counts rated principles from regulator ratings only', () => {
    const saved = new Map([
      [1, { self_score: 'observed', regulatory_score: null }],
      [2, { self_score: null, regulatory_score: 'observed' }],
      [3, { self_score: 'observed', regulatory_score: 'broadly_observed' }],
    ]);
    expect(countPfmiRated([1, 2, 3, 4], saved)).toBe(2);
  });
});

describe('PRU-05 — the institution rating is the risk of record only', () => {
  it('is empty when no entry exists', () => {
    expect(institutionRating(null)).toBeNull();
    expect(institutionRating(undefined)).toBeNull();
  });
  it('is the entry rating when one exists', () => {
    expect(institutionRating({ overall_rating: '2 - Satisfactory' })).toBe('2 - Satisfactory');
  });
});

describe('PRU-08 — separation refusals are worded plainly', () => {
  it('names the author and reviewer rules', () => {
    expect(assessmentRefusalMessage(new Error('REVIEWER_IS_AUTHOR: x'))).toMatch(/another officer must review/);
    expect(assessmentRefusalMessage(new Error('APPROVER_IS_REVIEWER: x'))).toMatch(/You reviewed this assessment/);
    expect(assessmentRefusalMessage(new Error('APPROVER_IS_AUTHOR: x'))).toMatch(/another officer must approve/);
  });
  it('passes unknown messages through', () => {
    expect(assessmentRefusalMessage(new Error('something else'))).toBe('something else');
  });
});
