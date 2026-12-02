import { describe, expect, it } from 'vitest';
import { planDecisionsFor, describePlanDecisionRefusal } from '@/lib/supervisoryPlanDecisions';

const names = (s: string) => planDecisionsFor(s).map(d => d.decision);

describe('supervisory plan next steps', () => {
  it('offers submission, never approval, on a draft', () => {
    expect(names('DRAFT')).toEqual(['submit_for_review', 'cancel']);
  });
  it('offers approval or return on a submitted plan', () => {
    expect(names('SUBMITTED')).toEqual(['approve', 'return', 'cancel']);
  });
  it('offers nothing on closed plans', () => {
    expect(names('COMPLETED')).toEqual([]);
    expect(names('CANCELLED')).toEqual([]);
  });
  it('requires a reason to return, complete or cancel', () => {
    for (const s of ['DRAFT', 'SUBMITTED', 'APPROVED', 'ACTIVE']) {
      for (const d of planDecisionsFor(s)) {
        expect(d.reasonRequired).toBe(['return', 'complete', 'cancel'].includes(d.decision));
      }
    }
  });
  it('explains a step taken in the wrong status', () => {
    expect(describePlanDecisionRefusal('transition_not_permitted: DRAFT -> APPROVED')).toMatch(/not available for the plan in its current status/);
  });
  it('explains a self-approval refusal in plain words', () => {
    expect(describePlanDecisionRefusal('not_authorized: the officer who prepared or submitted the plan cannot approve it')).toMatch(/different person/);
  });
});
