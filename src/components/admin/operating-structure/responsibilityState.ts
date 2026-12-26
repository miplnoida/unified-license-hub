/** One effective-date interpretation for responsibility screens. */
export function responsibilityState(row: { status?: string; ended_at?: string | null; effective_from?: string | null; effective_to?: string | null }, now = Date.now()): 'current' | 'future' | 'ended' {
  if (row.ended_at || (row.status && row.status !== 'active') || (row.effective_to && Date.parse(row.effective_to) <= now)) return 'ended';
  if (row.effective_from && Date.parse(row.effective_from) > now) return 'future';
  return 'current';
}
export function scopeIsCurrent(scope: any, portfolio: any, now = Date.now()) {
  return responsibilityState(portfolio, now) === 'current' && responsibilityState({
    ...scope, effective_from: scope.effective_from ?? portfolio.effective_from,
    effective_to: scope.effective_to ?? portfolio.effective_to,
  }, now) === 'current';
}
export function portfolioExpected(rows: any[], userId: string, regulatorId: string) {
  return rows.filter(p => p.user_id === userId && p.regulator_id === regulatorId)
    .sort((a,b) => a.id.localeCompare(b.id)).map(p => ({ id: p.id, updated_at: p.updated_at }));
}
