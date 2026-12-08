/**
 * Completeness of a table answer when the applicant presses Next.
 * This is a screen check only; the server's mandatory-item list
 * (`form_missing_required_items`) still treats any added row as an answer.
 */
function cellIsBlank(v: unknown): boolean {
  if (v === undefined || v === null) return true;
  if (typeof v === 'string') return v.trim() === '';
  if (Array.isArray(v)) return v.length === 0;
  return false;
}

export function tableRowIsBlank(row: unknown, columnIds: string[]): boolean {
  if (!row || typeof row !== 'object') return true;
  const r = row as Record<string, unknown>;
  const keys = columnIds.length > 0 ? columnIds : Object.keys(r);
  return keys.every((k) => cellIsBlank(r[k]));
}

/** Error text for a mandatory table whose rows are blank, or null. */
export function requiredTableError(label: string, value: unknown, columnIds: string[]): string | null {
  if (!Array.isArray(value) || value.length === 0) return null; // the plain "is required" check covers no rows
  const blank = value.map((row, i) => (tableRowIsBlank(row, columnIds) ? i + 1 : 0)).filter(Boolean);
  if (blank.length === 0) return null;
  if (blank.length === value.length) return `${label} is required — fill in at least one row`;
  return `${label}: row ${blank.join(', ')} is blank — fill it in or remove it`;
}
