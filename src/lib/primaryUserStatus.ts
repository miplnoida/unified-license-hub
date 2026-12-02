/**
 * Primary User status comes only from a current Primary User link to an
 * institution: active, already started and not ended. Account type alone
 * ("primary" is also what every public applicant carries) never counts.
 */
export interface InstitutionLinkRow {
  access_type?: string | null;
  is_active?: boolean | null;
  start_date?: string | null;
  end_date?: string | null;
}

export function hasCurrentPrimaryUserLink(
  rows: InstitutionLinkRow[] | null | undefined,
  now: Date = new Date(),
): boolean {
  const t = now.getTime();
  return (rows ?? []).some((r) => {
    if (r.access_type !== 'primary_user' || r.is_active !== true) return false;
    if (r.start_date && new Date(r.start_date).getTime() > t) return false;
    if (r.end_date && new Date(r.end_date).getTime() <= t) return false;
    return true;
  });
}
