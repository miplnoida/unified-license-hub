import { describe, expect, it } from 'vitest';
import { LEGACY_AUTO_MARKED_NOTE, stressAcknowledgementState } from './stressEventAcknowledgement';
import { describePlanDecisionRefusal } from './supervisoryPlanDecisions';

describe('stress event acknowledgement state', () => {
  it('a new event is unacknowledged', () => {
    expect(stressAcknowledgementState({ notified: false, acknowledged_at: null })).toEqual({ kind: 'unacknowledged' });
  });

  it('an event marked automatically by the previous system is not acknowledged', () => {
    expect(stressAcknowledgementState({ notified: true, acknowledged_at: null })).toEqual({ kind: 'legacy_auto_marked' });
    expect(LEGACY_AUTO_MARKED_NOTE).toBe('Marked automatically by the previous system; no supervisor review recorded.');
  });

  it('a supervisor acknowledgement shows the name and time, even on a previously auto-marked event', () => {
    expect(
      stressAcknowledgementState({ notified: true, acknowledged_at: '2026-12-11T10:00:00Z', acknowledged_by_name: 'Dana Clarke' }),
    ).toEqual({ kind: 'acknowledged', at: '2026-12-11T10:00:00Z', by: 'Dana Clarke' });
  });
});

describe('plan completion refusal', () => {
  it('names the open examinations and assessments', () => {
    expect(
      describePlanDecisionRefusal('plan_has_open_work: 2 examination(s) still open (fieldwork, planned); 1 assessment(s) not finished (draft)'),
    ).toBe(
      'This plan cannot be completed yet: 2 examination(s) still open (fieldwork, planned); 1 assessment(s) not finished (draft). Close or cancel the examinations and finish the assessments first.',
    );
  });
});
