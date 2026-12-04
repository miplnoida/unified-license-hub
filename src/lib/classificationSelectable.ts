/**
 * A sector, sub-sector or category can be chosen for a new application only
 * while it is active. The value already stored on a resumed draft stays
 * visible so the draft still shows what it was classified as.
 */
export function isSelectableClassification(
  row: { id: string; status?: string | null } | null | undefined,
  currentId?: string | null,
): boolean {
  if (!row) return false;
  if (currentId && row.id === currentId) return true;
  const status = (row.status ?? 'active').toString().toLowerCase();
  return status === 'active';
}
