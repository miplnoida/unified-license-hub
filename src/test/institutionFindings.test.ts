import { describe, expect, it } from 'vitest';
import { institutionFindingError, institutionNextStep } from '@/lib/institutionFindings';

describe('institution steps on a corrective action', () => {
  it('lets the institution submit an action plan only while the action is open', () => {
    expect(institutionNextStep('OPEN')?.toStatus).toBe('ACTION_PLAN_SUBMITTED');
  });
  it('lets the institution submit evidence only while implementing', () => {
    expect(institutionNextStep('IMPLEMENTING')?.toStatus).toBe('EVIDENCE_SUBMITTED');
  });
  it('offers no step for regulator-owned stages', () => {
    for (const s of ['ACTION_PLAN_SUBMITTED', 'UNDER_REVIEW', 'ACCEPTED', 'EVIDENCE_SUBMITTED', 'VALIDATION', 'EFFECTIVE', 'INEFFECTIVE', 'CLOSED']) {
      expect(institutionNextStep(s)).toBeNull();
    }
  });
  it('explains server refusals in plain words', () => {
    expect(institutionFindingError('evidence_required: attach at least one supporting document')).toBe('Attach at least one supporting document.');
    expect(institutionFindingError('not_authorized: this step is reserved')).toContain('not addressed to your institution');
  });
});
