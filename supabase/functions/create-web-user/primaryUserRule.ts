// DEF-E4-26 (owner decision, 2 Dec 2026): an institution has one active Primary User.
// Pure rule, shared by the function and its test. Who currently holds the position is
// decided only by the database routine `entity_primary_user_status_internal` (current
// link or current approved membership: started, not ended) — the same routine behind the
// staff notice and the Create Primary User button, so the three can never disagree.

export const PRIMARY_USER_EXISTS_MESSAGE =
  "This institution already has a Primary User. Use the Primary User change process to replace them. No account was created.";
export const PRIMARY_USER_CHECK_FAILED_MESSAGE =
  "The institution's current Primary User could not be checked. No account was created.";

export type PrimaryUserRefusal =
  | { error: string; code: "PRIMARY_USER_EXISTS" }
  | { error: string; code: "PRIMARY_USER_CHECK_FAILED" };

/** `true`/`false` from the routine's answer; `null` when the answer is missing or malformed. */
export function hasPrimaryFromStatus(status: unknown): boolean | null {
  if (!status || typeof status !== "object") return null;
  const value = (status as Record<string, unknown>).has_primary;
  return typeof value === "boolean" ? value : null;
}

/**
 * Null when the account may be created; otherwise the refusal to return.
 * An unreadable status refuses (fail closed): no Primary User is created on a guess.
 */
export function secondPrimaryRefusal(userType: unknown, status: unknown): PrimaryUserRefusal | null {
  if (userType !== "primary") return null;
  const hasPrimary = hasPrimaryFromStatus(status);
  if (hasPrimary === null) return { error: PRIMARY_USER_CHECK_FAILED_MESSAGE, code: "PRIMARY_USER_CHECK_FAILED" };
  return hasPrimary ? { error: PRIMARY_USER_EXISTS_MESSAGE, code: "PRIMARY_USER_EXISTS" } : null;
}
