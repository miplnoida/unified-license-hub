// A respondent row needs an identity (a licensed institution, or a legal, trading or agent name),
// which the database also enforces. Empty extra rows from the form are dropped; a row that has
// details but no identity is reported back to the complainant instead of failing the whole filing.

export interface RespondentRow {
  is_primary: boolean;
  licensee_id: string | null;
  legal_name: string | null;
  trading_name: string | null;
  agent_name: string | null;
  [key: string]: unknown;
}

const DETAIL_FIELDS = [
  "website", "email", "phone", "address", "country", "online_reference", "service_offered",
  "related_principal_licensee_id", "related_principal_name", "consumer_notes",
];

export const hasIdentity = (r: RespondentRow) =>
  !!(r.licensee_id || r.legal_name || r.trading_name || r.agent_name);

const hasDetails = (r: RespondentRow) => DETAIL_FIELDS.some((f) => !!r[f]);

export function screenRespondents<T extends RespondentRow>(rows: T[]): { kept: T[]; unnamed: number } {
  const kept = rows.filter((r) => hasIdentity(r) || hasDetails(r));
  const unnamed = kept.filter((r) => !hasIdentity(r)).length;
  if (kept.length && !kept.some((r) => r.is_primary)) kept[0] = { ...kept[0], is_primary: true };
  return { kept, unnamed };
}
