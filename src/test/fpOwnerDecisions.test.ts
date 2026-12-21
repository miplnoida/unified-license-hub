import { describe, expect, it } from 'vitest';
import {
  computeTally, eligibleVoters, parseProposedConditions, proposedConditionsProblem, recusalReasonProblem,
} from '@/lib/fp/committeeTally';
import { collectProposals, outcomeNeedsProposalResolution, resolveProposals } from '@/lib/fp/proposedConditions';
import { conditionBlocksLicensing, conditionTimingLabel } from '@/lib/fp/conditionTiming';

describe('"Approve with conditions" is a favourable vote', () => {
  const committee = { quorum: 3, approval_threshold_pct: 60 };
  it('counts toward the approval threshold', () => {
    // 1 approve + 1 conditional + 1 reject: 2 of 3 favourable = 66.67%, above 60%.
    // Counted against, it would be 33.33% and rejected.
    const t = computeTally(
      [{ vote: 'approve', weight: 1 }, { vote: 'conditional', weight: 1 }, { vote: 'reject', weight: 1 }],
      committee,
    );
    expect(t.approvalPct).toBeCloseTo(66.67, 1);
    expect(t.outcome).toBe('APPROVED_WITH_CONDITIONS');
  });
  it('requires proposed conditions for a conditional vote only', () => {
    expect(proposedConditionsProblem('conditional', '')).not.toBeNull();
    expect(proposedConditionsProblem('conditional', 'abc')).not.toBeNull();
    expect(proposedConditionsProblem('conditional', 'Complete AML refresher training\n')).toBeNull();
    expect(proposedConditionsProblem('approve', '')).toBeNull();
    expect(parseProposedConditions(' First condition \n\n Second condition ')).toEqual(['First condition', 'Second condition']);
  });
});

describe('Recusal', () => {
  const members = [
    { id: 'm1', is_active: true }, { id: 'm2', is_active: true }, { id: 'm3', is_active: true },
    { id: 'm4', is_active: false },
  ];
  it('requires a reason of at least 10 characters', () => {
    expect(recusalReasonProblem('conflict')).not.toBeNull();
    expect(recusalReasonProblem('Close relative of the applicant')).toBeNull();
  });
  it('leaves a recused member out of the count without lowering the quorum', () => {
    expect(eligibleVoters(members, ['m3'])).toBe(2);
    const committee = { quorum: 3, approval_threshold_pct: 50 };
    // Two eligible members both approve: quorum of 3 is still required, so no decision.
    const t = computeTally(
      [{ vote: 'approve', weight: 1, member_id: 'm1' }, { vote: 'approve', weight: 1, member_id: 'm2' }],
      committee, ['m3'],
    );
    expect(t.quorumMet).toBe(false);
    expect(t.outcome).toBe('PENDING');
  });
  it('never counts a vote attributed to a recused member', () => {
    const t = computeTally(
      [{ vote: 'approve', weight: 1, member_id: 'm1' }, { vote: 'reject', weight: 5, member_id: 'm3' }],
      { quorum: 1, approval_threshold_pct: 50 }, ['m3'],
    );
    expect(t.totalVotes).toBe(1);
    expect(t.approvalPct).toBe(100);
  });
});

describe('Proposed conditions are addressed in the determination', () => {
  const proposals = collectProposals([
    { vote: 'conditional', member_id: 'm1', proposed_conditions: [{ id: 'p1', text: 'Complete AML training' }, { id: 'p2', text: 'Quarterly attestations' }] },
    { vote: 'approve', member_id: 'm2', proposed_conditions: null },
  ]);
  it('collects proposals from conditional votes only', () => {
    expect(proposals.map((p) => p.id)).toEqual(['p1', 'p2']);
  });
  it('blocks until every proposal is adopted or declined with a reason', () => {
    expect(resolveProposals(proposals, {}).problem).not.toBeNull();
    expect(resolveProposals(proposals, {
      p1: { action: 'adopt', preLicensing: true, reason: '' },
      p2: { action: 'decline', preLicensing: false, reason: 'short' },
    }).problem).not.toBeNull();
  });
  it('returns adopted conditions and declined proposals once all are addressed', () => {
    const r = resolveProposals(proposals, {
      p1: { action: 'adopt', preLicensing: true, reason: '' },
      p2: { action: 'decline', preLicensing: false, reason: 'Already covered by the licence terms' },
    });
    expect(r.problem).toBeNull();
    expect(r.conditions).toEqual([
      { category: 'other', description: 'Complete AML training', pre_licensing_required: true, proposal_id: 'p1' },
    ]);
    expect(r.declinedProposals).toEqual([{ proposal_id: 'p2', reason: 'Already covered by the licence terms' }]);
  });
  it('applies to favourable outcomes only', () => {
    expect(outcomeNeedsProposalResolution('conditional')).toBe(true);
    expect(outcomeNeedsProposalResolution('fit')).toBe(true);
    expect(outcomeNeedsProposalResolution('not_fit')).toBe(false);
  });
});

describe('Conditionally Fit at licensing', () => {
  it('blocks on an outstanding before-licensing condition only', () => {
    expect(conditionBlocksLicensing({ pre_licensing_required: true, status: 'open' })).toBe(true);
    expect(conditionBlocksLicensing({ pre_licensing_required: true, status: 'satisfied' })).toBe(false);
    expect(conditionBlocksLicensing({ pre_licensing_required: true, status: 'waived' })).toBe(false);
    expect(conditionBlocksLicensing({ pre_licensing_required: false, status: 'open' })).toBe(false);
  });
  it('treats a condition recorded before the distinction existed as before-licensing', () => {
    expect(conditionBlocksLicensing({ pre_licensing_required: null, status: 'open' })).toBe(true);
    expect(conditionTimingLabel(null)).toBe('Before licensing');
    expect(conditionTimingLabel(false)).toBe('Ongoing');
  });
});
