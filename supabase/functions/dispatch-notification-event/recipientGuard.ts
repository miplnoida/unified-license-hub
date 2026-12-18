/**
 * Payload fields that name who is notified. A signed-in caller who is not regulator staff can
 * never choose a recipient: these fields are dropped from their request (their own id excepted)
 * and the stored record supplies the values instead.
 */
const RECIPIENT_NAMING_FIELDS = [
  "owner_id", "assigned_to", "holder_user_id", "recipient_id", "recipient_user_id", "recipient_email",
  "created_by", "investigator_id", "assigned_investigator", "assignee_id", "assigned_user_id",
  "assigned_officer_id", "applicant_id", "requested_by", "approver_id", "new_user_id", "monitoring_owner",
  "individual_user_id", "individual_email", "drafter_id", "affected_user_id", "submitted_by",
  "previous_assignee_id", "new_assignee_id", "member_user_ids", "member_user_id", "lead_supervisor_id",
  "invited_user_id", "initiated_by", "filed_by", "assessor_id", "licensee_id", "entity_id",
] as const;

/** Keys a notification's recipient rules read from the payload. */
export function recipientRuleKeys(rules: unknown): string[] {
  if (!Array.isArray(rules)) return [];
  return rules
    .filter((r) => r && typeof r === "object" && ["payload_user", "custom_email"].includes(String((r as { type?: unknown }).type)))
    .map((r) => (r as { key?: unknown }).key)
    .filter((k): k is string => typeof k === "string" && k.length > 0);
}

export function stripRecipientNamingFields(
  payload: Record<string, unknown>,
  callerId: string | null,
  extraKeys: string[] = [],
): Record<string, unknown> {
  const clean: Record<string, unknown> = { ...payload };
  for (const key of new Set<string>([...RECIPIENT_NAMING_FIELDS, ...extraKeys])) {
    const value = clean[key];
    if (value === undefined) continue;
    const own = callerId && (Array.isArray(value) ? value.map(String).includes(callerId) : String(value) === callerId);
    if (own) clean[key] = Array.isArray(value) ? [callerId] : callerId;
    else delete clean[key];
  }
  return clean;
}
