// How an information request and its items are described on screen.
// A resubmitted application marks the request "responded" without answering
// each item, so items left unanswered must not read as still waiting on the
// applicant.

export type RfiItemDisplay = { label: string; tone: 'done' | 'resubmitted' | 'closed' | 'waiting' };

type ItemLike = { response_status: string; responses?: unknown[] | null };

const itemAnswered = (item: ItemLike) =>
  item.response_status === 'responded' || (item.responses?.length ?? 0) > 0;

export function rfiItemDisplay(rfiStatus: string, item: ItemLike): RfiItemDisplay {
  if (item.response_status === 'responded') return { label: 'responded', tone: 'done' };
  if (rfiStatus === 'closed' || rfiStatus === 'cancelled') return { label: 'closed', tone: 'closed' };
  if (rfiStatus === 'responded' && !itemAnswered(item)) return { label: 'addressed in resubmission', tone: 'resubmitted' };
  return { label: item.response_status, tone: 'waiting' };
}

/** True when the request was answered by resubmitting the application rather than item by item. */
export function rfiAnsweredByResubmission(rfiStatus: string, items: ItemLike[] | undefined): boolean {
  return rfiStatus === 'responded' && (items ?? []).some((i) => !itemAnswered(i));
}

/**
 * Request statuses whose unanswered items count towards the RFI tab badge.
 * An applicant has nothing left to do once a request is "responded"; staff
 * still have it to review and close.
 */
export function rfiBadgeStatuses(isInternal: boolean): string[] {
  return isInternal ? ['open', 'responded'] : ['open'];
}
