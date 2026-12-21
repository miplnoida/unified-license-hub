/**
 * Whether an institution membership is in force right now: approved, already
 * started and not ended. Mirrors the server rule `entity_membership_current`,
 * so a screen never lists an institution the server will refuse.
 */
export function isMembershipCurrent(
  membership: { status?: string | null; effective_from?: string | null; effective_to?: string | null },
  now: number = Date.now(),
): boolean {
  if ((membership.status ?? '').toUpperCase() !== 'APPROVED') return false;
  if (membership.effective_from && new Date(membership.effective_from).getTime() > now) return false;
  if (membership.effective_to && new Date(membership.effective_to).getTime() <= now) return false;
  return true;
}
