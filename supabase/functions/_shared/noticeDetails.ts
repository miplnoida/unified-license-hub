/**
 * Fills the names a notice needs from the records the trusted caller already named, so a caller
 * that sends only identifiers never leaves a notice unsent for a missing name.
 * Values that were sent always win; nothing is invented when a record has no name.
 */
interface Reader {
  // deno-lint-ignore no-explicit-any
  from(table: string): any;
}

async function readRow(admin: Reader, table: string, columns: string, id: unknown): Promise<Record<string, unknown> | null> {
  if (typeof id !== "string" || !id) return null;
  const { data } = await admin.from(table).select(columns).eq("id", id).maybeSingle();
  return (data as Record<string, unknown> | null) ?? null;
}

const text = (value: unknown): string => (typeof value === "string" ? value.trim() : "");

export async function fillNoticeDetails(admin: Reader, vars: Record<string, unknown>): Promise<Record<string, unknown>> {
  const out = { ...vars };
  if (!text(out.application_number) && out.application_id) {
    const row = await readRow(admin, "applications", "application_number", out.application_id);
    if (text(row?.application_number)) out.application_number = text(row?.application_number);
  }
  if ((!text(out.licensee_name) || !text(out.entity_name)) && (out.licensee_id || out.entity_id)) {
    const row = await readRow(admin, "licensees", "name", out.licensee_id || out.entity_id);
    const name = text(row?.name);
    if (name) {
      if (!text(out.licensee_name)) out.licensee_name = name;
      if (!text(out.entity_name)) out.entity_name = name;
    }
  }
  // Some of these notices reach the applicant, who must not be told an officer's name.
  if (!text(out.reviewer_name)) out.reviewer_name = "The reviewing officer";
  return out;
}

/**
 * The sending service answers with a value instead of throwing.
 * - `sent`: accepted, or deliberately withheld and recorded as such.
 * - `recorded`: the provider refused it; the service already stored the outcome and next attempt.
 * - `unrecorded`: the call never completed, so the caller must store the failure itself.
 */
export function sendOutcome(result: { data?: unknown; error?: unknown } | null | undefined):
  { state: "sent" | "recorded" | "unrecorded"; message?: string } {
  if (result?.error) {
    return { state: "unrecorded", message: text((result.error as { message?: unknown })?.message) || "send_failed" };
  }
  const data = result?.data as { success?: unknown; skipped?: unknown; error?: unknown } | null | undefined;
  if (data && data.success === false && !data.skipped) return { state: "recorded", message: text(data.error) || "send_failed" };
  return { state: "sent" };
}

/** Events whose screens record the same remark on the record before the notice is raised. */
const STAFF_REMARK_EVENTS = /^(return\.|payment\.)/;

/**
 * A staff remark placed in someone else's notice: plain text of limited length, without markup or
 * addresses to follow, and only for the events whose screens record that remark. Null drops it.
 */
export function staffRemark(eventKey: string, value: unknown): string | null {
  if (!STAFF_REMARK_EVENTS.test(eventKey) || typeof value !== "string") return null;
  const plain = value.replace(/<[^>]*>/g, " ")
    .replace(/\b(?:[a-z][a-z0-9+.-]*:\/\/|www\.)\S+/gi, "[link removed]")
    .replace(/[^\S\n]+/g, " ").trim();
  return plain ? plain.slice(0, 2000) : null;
}
