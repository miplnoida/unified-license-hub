import { describe, expect, it } from 'vitest';
import { appointmentPosition, currentDetermination } from '@/lib/fp/registerStatus';
import { computeTally, voteJustificationProblem } from '@/lib/fp/committeeTally';
import { formatDateOnly } from '@/lib/datetime';

describe('Individual Register keeps appointment and determination separate', () => {
  const roles = [
    { individual_id: 'a', is_current: true },
    { individual_id: 'b', is_current: false },
  ];
  it('shows a ceased appointment as ceased, not as a current one', () => {
    expect(appointmentPosition(roles, 'b')).toMatchObject({ state: 'ceased', current: 0, ceased: 1 });
    expect(appointmentPosition(roles, 'a').state).toBe('current');
    expect(appointmentPosition(roles, 'c').state).toBe('none');
  });
  it('shows a Not Fit outcome as adverse and a missing one as not determined', () => {
    const dets = [{ individual_id: 'b', outcome: 'not_fit' }, { individual_id: 'a', outcome: 'conditional' }];
    expect(currentDetermination(dets, 'b')).toEqual({ label: 'Not Fit', tone: 'adverse' });
    expect(currentDetermination(dets, 'a')).toEqual({ label: 'Conditionally Fit', tone: 'conditional' });
    expect(currentDetermination(dets, 'c')).toEqual({ label: 'Not determined', tone: 'neutral' });
  });
});

describe('Committee tally follows the decision routine', () => {
  const committee = { quorum: 2, approval_threshold_pct: 60 };
  it('leaves abstentions out of the approval percentage', () => {
    const t = computeTally([{ vote: 'approve', weight: 1 }, { vote: 'approve', weight: 1 }, { vote: 'abstain', weight: 1 }], committee);
    expect(t.approvalPct).toBe(100);
    expect(t.outcome).toBe('APPROVED');
  });
  it('reports approved with conditions when a conditional vote is part of an approved result', () => {
    const t = computeTally([{ vote: 'approve', weight: 3 }, { vote: 'conditional', weight: 1 }], committee);
    expect(t.approvalPct).toBe(100);
    expect(t.outcome).toBe('APPROVED_WITH_CONDITIONS');
  });
  it('is pending below quorum and when every vote is an abstention', () => {
    expect(computeTally([{ vote: 'approve', weight: 5 }], committee).outcome).toBe('PENDING');
    expect(computeTally([{ vote: 'abstain', weight: 1 }, { vote: 'abstain', weight: 1 }], committee).outcome).toBe('PENDING');
  });
  it('requires a reason of 10 characters for reject and conditional votes only', () => {
    expect(voteJustificationProblem('conditional', 'too short')).not.toBeNull();
    expect(voteJustificationProblem('reject', 'Unresolved court judgment')).toBeNull();
    expect(voteJustificationProblem('approve', '')).toBeNull();
  });
});

describe('Date of birth display', () => {
  it('shows the stored calendar date unchanged', () => {
    expect(formatDateOnly('1978-04-12')).toBe('1978-04-12');
  });
});
