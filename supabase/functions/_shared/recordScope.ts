// Record-level scope decisions shared by backend functions that read with full
// backend rights. A module permission alone never entitles a caller to a named
// record: the record must also be readable under the same rule the database
// applies to that caller. Anything not positively allowed is refused.

export type ScopeRpc = (
  fn: string,
  args: Record<string, unknown>,
) => PromiseLike<{ data: unknown; error: unknown }>;

export type ScopeDecision = "allowed" | "forbidden";

const UUID_RE = /^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i;

export function isUuid(value: unknown): value is string {
  return typeof value === "string" && UUID_RE.test(value);
}

/**
 * May this user read this filed return? Defers to `can_read_return_filed`, the
 * database rule for return rows (super admin, all-entities permission, scoped
 * permission, entity assignment or the filing institution). An unknown return
 * is refused the same way as a return outside scope, so ids cannot be probed.
 */
export async function returnScopeDecision(rpc: ScopeRpc, userId: string, returnId: unknown): Promise<ScopeDecision> {
  if (!isUuid(userId) || !isUuid(returnId)) return "forbidden";
  try {
    const { data, error } = await rpc("can_read_return_filed", { _user_id: userId, _return_id: returnId });
    return !error && data === true ? "allowed" : "forbidden";
  } catch {
    return "forbidden";
  }
}

/**
 * May this caller read this record (an uploaded file, a fit-and-proper
 * assessment)? `readAsCaller` must run with the caller's own session so the
 * database read rules decide; the record is allowed only when that read
 * returns exactly the requested row.
 */
export async function fileScopeDecision(
  readAsCaller: (fileId: string) => PromiseLike<{ data: unknown; error: unknown }>,
  fileId: unknown,
): Promise<ScopeDecision> {
  if (!isUuid(fileId)) return "forbidden";
  try {
    const { data, error } = await readAsCaller(fileId);
    const row = data as { id?: unknown } | null;
    return !error && !!row && row.id === fileId ? "allowed" : "forbidden";
  } catch {
    return "forbidden";
  }
}
