/**
 * Committee vote tally shown on screen. Mirrors the decision routine
 * `fp_record_committee_decision`, which stays the authority:
 *  - quorum counts members who voted, not weight;
 *  - abstentions are recorded but left out of the approval percentage;
 *  - "approve with conditions" is a favourable vote: the percentage is
 *    approve + conditional weight over approve + conditional + reject;
 *  - an approved result carrying any conditional vote is "approved with conditions";
 *  - a recused member cannot vote and is left out of the count, while the
 *    configured minimum quorum is never reduced.
 */
export type CommitteeVoteChoice = 'approve' | 'conditional' | 'reject' | 'abstain';

export const VOTES_NEEDING_JUSTIFICATION: readonly string[] = ['reject', 'conditional'];
export const VOTE_JUSTIFICATION_MIN = 10;

/** Message for a vote that the server would refuse for a missing reason, or null. */
export function voteJustificationProblem(vote: string, justification: string): string | null {
  if (!VOTES_NEEDING_JUSTIFICATION.includes(vote)) return null;
  return justification.trim().length >= VOTE_JUSTIFICATION_MIN
    ? null
    : `A justification of at least ${VOTE_JUSTIFICATION_MIN} characters is required for a reject or conditional vote.`;
}

export const PROPOSED_CONDITION_MIN = 5;

/** Splits the "one condition per line" entry into the list the server stores. */
export function parseProposedConditions(text: string): string[] {
  return text.split('\n').map((l) => l.trim()).filter((l) => l.length > 0);
}

/** Message for a conditional vote the server would refuse for missing conditions, or null. */
export function proposedConditionsProblem(vote: string, text: string): string | null {
  if (vote !== 'conditional') return null;
  const items = parseProposedConditions(text);
  if (items.length === 0) return 'State at least one proposed condition for an "approve with conditions" vote.';
  return items.every((i) => i.length >= PROPOSED_CONDITION_MIN)
    ? null
    : `Each proposed condition needs at least ${PROPOSED_CONDITION_MIN} characters.`;
}

/** Message for a recusal the server would refuse for a missing reason, or null. */
export function recusalReasonProblem(reason: string): string | null {
  return reason.trim().length >= VOTE_JUSTIFICATION_MIN
    ? null
    : `A recusal reason of at least ${VOTE_JUSTIFICATION_MIN} characters is required.`;
}

/**
 * Members still able to vote after recusals. When this is below the configured
 * quorum, no decision can be taken for the case.
 */
export function eligibleVoters(
  members: ReadonlyArray<{ id: string; is_active: boolean }>,
  recusedMemberIds: ReadonlyArray<string>,
): number {
  return members.filter((m) => m.is_active && !recusedMemberIds.includes(m.id)).length;
}

interface Bucket { count: number; weight: number }

export interface VoteTally {
  totalVotes: number;
  totalWeight: number;
  approve: Bucket;
  conditional: Bucket;
  reject: Bucket;
  abstain: Bucket;
  approvalPct: number;
  quorumMet: boolean;
  outcome: 'APPROVED' | 'APPROVED_WITH_CONDITIONS' | 'REJECTED' | 'PENDING';
}

export function computeTally(
  allVotes: ReadonlyArray<{ vote: string; weight: number; member_id?: string }>,
  committee: { quorum: number; approval_threshold_pct: number },
  recusedMemberIds: ReadonlyArray<string> = [],
): VoteTally {
  const votes = allVotes.filter((v) => !v.member_id || !recusedMemberIds.includes(v.member_id));
  const approve = { count: 0, weight: 0 };
  const conditional = { count: 0, weight: 0 };
  const reject = { count: 0, weight: 0 };
  const abstain = { count: 0, weight: 0 };

  for (const v of votes) {
    const w = Number(v.weight) || 0;
    const bucket =
      v.vote === 'approve' ? approve
      : v.vote === 'conditional' ? conditional
      : v.vote === 'reject' ? reject
      : abstain;
    bucket.count += 1;
    bucket.weight += w;
  }

  const totalVotes = votes.length;
  const decidingWeight = approve.weight + conditional.weight + reject.weight;
  const totalWeight = decidingWeight + abstain.weight;
  const approvalPct = decidingWeight > 0 ? ((approve.weight + conditional.weight) / decidingWeight) * 100 : 0;
  const quorumMet = totalVotes >= committee.quorum && decidingWeight > 0;

  let outcome: VoteTally['outcome'] = 'PENDING';
  if (quorumMet) {
    outcome = approvalPct >= committee.approval_threshold_pct
      ? (conditional.weight > 0 ? 'APPROVED_WITH_CONDITIONS' : 'APPROVED')
      : 'REJECTED';
  }

  return { totalVotes, totalWeight, approve, conditional, reject, abstain, approvalPct, quorumMet, outcome };
}
