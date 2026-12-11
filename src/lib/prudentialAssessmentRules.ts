/**
 * Prudential assessment rules mirrored from the server (Fix 8).
 * The server stays the authority; these helpers only keep the screens honest:
 *  - `prudential_assessment_transition` refusal codes → plain wording;
 *  - PFMI "rated" means the regulator's rating, never the operator's
 *    self-assessment (same test as `pfmi_complete_assessment`);
 *  - the institution rating is the current risk-of-record entry only.
 */

const REFUSALS: Array<[string, string]> = [
  ['REVIEWER_IS_AUTHOR', 'You prepared this assessment, so another officer must review or return it.'],
  ['APPROVER_IS_AUTHOR', 'You prepared this assessment, so another officer must approve it.'],
  ['APPROVER_IS_REVIEWER', 'You reviewed this assessment, so another officer must approve it.'],
  ['APPROVAL_REQUIRES_REVIEW', 'This assessment must be reviewed before it can be approved.'],
  ['FILING_REQUIRED', 'Approval needs an accepted filing of the institution, or a recorded reason why no filing was relied on. Return the assessment to its author.'],
  ['FILING_VERSION_NOT_ACCEPTED', 'The linked filing version is not the institution\u2019s accepted version. Return the assessment so the link can be refreshed.'],
  ['FILING_NOT_OWNED', 'That filing belongs to another institution and cannot be linked to this assessment.'],
  ['FILING_NOT_FOUND', 'That filing could not be found.'],
  ['FILING_LINKED', 'A filing is linked to this assessment, so \u201cNo filing relied on\u201d cannot be recorded.'],
  ['NO_FILING_REASON_REQUIRED', 'Give the reason no filing was relied on (at least 10 characters).'],
  ['COMPONENT_RATINGS_FROZEN', 'Component ratings are frozen from submission until the assessment is returned.'],
];

/** Plain wording for a server refusal; unknown messages pass through unchanged. */
export function assessmentRefusalMessage(raw: unknown): string {
  const text = String((raw as { message?: string })?.message ?? raw ?? '');
  for (const [code, message] of REFUSALS) {
    if (text.includes(code)) return message;
  }
  return text || 'The request could not be completed.';
}

export interface PfmiPrincipleScores {
  regulatory_score?: string | null;
  self_score?: string | null;
}

/** Only the regulator's rating counts as rated. */
export function isPfmiPrincipleRated(row?: PfmiPrincipleScores | null): boolean {
  return !!row?.regulatory_score;
}

/** The score shown as the principle's rating: the regulator's, or none. */
export function pfmiRegulatorScore(row?: PfmiPrincipleScores | null): string | null {
  return row?.regulatory_score || null;
}

export function countPfmiRated(
  principleNumbers: number[],
  saved: Map<number, PfmiPrincipleScores | undefined>,
): number {
  return principleNumbers.filter((n) => isPfmiPrincipleRated(saved.get(n))).length;
}

/** PFMI assessment status in plain words (Fix 11). */
export function pfmiStatusLabel(status?: string | null): string {
  switch (status) {
    case 'in_progress': return 'In progress';
    case 'pending_approval': return 'Pending approval';
    case 'completed': return 'Completed';
    default: return status || '—';
  }
}

/** Ratings and the summary can be changed only while in progress (same test as the server). */
export function isPfmiEditable(status?: string | null): boolean {
  return status === 'in_progress';
}

/** The overall rating an approval would record: the weakest regulator rating, ignoring "not applicable". */
export function pfmiProposedOverall(rows: Array<PfmiPrincipleScores | null | undefined>): string | null {
  const scores = rows.map((r) => r?.regulatory_score).filter((v): v is string => !!v && v !== 'not_applicable');
  if (rows.some((r) => !r?.regulatory_score)) return null;
  if (scores.includes('not_observed')) return 'not_observed';
  if (scores.includes('partly_observed')) return 'partly_observed';
  if (scores.includes('broadly_observed')) return 'broadly_observed';
  return 'observed';
}

/** Principles whose rating opens a supervisory action on approval. */
export function pfmiNeedsFollowUp(score?: string | null): boolean {
  return score === 'partly_observed' || score === 'not_observed';
}

export const PFMI_NO_INSTITUTION_WARNING =
  'No supervisory actions can be opened for this operator: not linked to a licensed institution.';

export interface RiskOfRecordEntry {
  id: string;
  version_number: number;
  assessment_id: string;
  overall_rating: string | null;
  period_start: string | null;
  period_end: string | null;
  approved_at: string | null;
  approved_by_name?: string | null;
  is_current?: boolean;
  source?: 'approval' | 'backfill' | string;
  no_filing_relied_on?: string | null;
  changed_since_submission?: string | null;
  filing_reference?: string | null;
}

/** The institution's rating is the current risk-of-record entry, or nothing. */
export function institutionRating(entry?: Pick<RiskOfRecordEntry, 'overall_rating'> | null): string | null {
  return entry?.overall_rating || null;
}
