/**
 * Conditions proposed by committee members in an "approve with conditions"
 * vote. A favourable determination must address each one: adopt it as a
 * condition, or decline it with a reason. The server enforces the same rule
 * when the determination is finalised.
 */
import type { FpDeclinedProposal, FpDeterminationConditionInput } from '@/lib/fpGovernedOps';

export const DECLINE_REASON_MIN = 10;

export interface ProposedCondition { id: string; text: string; member_id?: string }

export interface ProposalChoice {
  action: 'adopt' | 'decline' | '';
  /** adopt: must it be met before a licence can be approved? */
  preLicensing: boolean;
  /** decline: why the condition is not taken up. */
  reason: string;
}

export const EMPTY_CHOICE: ProposalChoice = { action: '', preLicensing: false, reason: '' };

/** Outcomes for which proposed conditions must be addressed. */
export function outcomeNeedsProposalResolution(outcome: string): boolean {
  return ['approved', 'conditional', 'fit'].includes(outcome);
}

/** Flattens the proposals stored on conditional votes. */
export function collectProposals(
  votes: ReadonlyArray<{ vote: string; member_id?: string; proposed_conditions?: unknown }>,
): ProposedCondition[] {
  const out: ProposedCondition[] = [];
  for (const v of votes) {
    if (v.vote !== 'conditional' || !Array.isArray(v.proposed_conditions)) continue;
    for (const p of v.proposed_conditions as Array<{ id?: unknown; text?: unknown }>) {
      if (typeof p?.id === 'string' && typeof p?.text === 'string') {
        out.push({ id: p.id, text: p.text, member_id: v.member_id });
      }
    }
  }
  return out;
}

export interface ProposalResolution {
  conditions: FpDeterminationConditionInput[];
  declinedProposals: FpDeclinedProposal[];
  /** Message for the first proposal still unaddressed, or null. */
  problem: string | null;
}

export function resolveProposals(
  proposals: ReadonlyArray<ProposedCondition>,
  choices: Readonly<Record<string, ProposalChoice>>,
): ProposalResolution {
  const conditions: FpDeterminationConditionInput[] = [];
  const declinedProposals: FpDeclinedProposal[] = [];
  let problem: string | null = null;
  for (const p of proposals) {
    const c = choices[p.id] ?? EMPTY_CHOICE;
    if (c.action === 'adopt') {
      conditions.push({
        category: 'other',
        description: p.text,
        pre_licensing_required: c.preLicensing,
        proposal_id: p.id,
      });
    } else if (c.action === 'decline' && c.reason.trim().length >= DECLINE_REASON_MIN) {
      declinedProposals.push({ proposal_id: p.id, reason: c.reason.trim() });
    } else if (!problem) {
      problem = c.action === 'decline'
        ? `Give a reason of at least ${DECLINE_REASON_MIN} characters for each declined condition.`
        : 'Adopt or decline every condition proposed by the committee.';
    }
  }
  return { conditions, declinedProposals, problem };
}
