// DEF-E4-26 (owner decision, 2 Dec 2026): an institution has one active Primary User.
// Pure rule, shared by the function and its test: who currently holds the Primary User
// position of an institution, and whether creating another one must be refused.

export interface PrimaryLinkRow {
  user_id: string | null;
  is_active: boolean | null;
}

export interface PrimaryMembershipRow {
  user_id: string | null;
  status: string | null;
  effective_to?: string | null;
}

export const PRIMARY_USER_EXISTS_MESSAGE =
  "This institution already has a Primary User. Use the Primary User change process to replace them. No account was created.";

/** Accounts that hold the institution's Primary User position in either store. */
export function activePrimaryUserIds(
  links: PrimaryLinkRow[] | null | undefined,
  memberships: PrimaryMembershipRow[] | null | undefined,
  now: Date = new Date(),
): string[] {
  const ids = new Set<string>();
  for (const link of links ?? []) {
    if (link?.is_active === true && link.user_id) ids.add(link.user_id);
  }
  for (const m of memberships ?? []) {
    if (!m?.user_id || String(m.status ?? "").toUpperCase() !== "APPROVED") continue;
    if (m.effective_to && new Date(m.effective_to).getTime() <= now.getTime()) continue;
    ids.add(m.user_id);
  }
  return [...ids];
}

/** Null when the account may be created; otherwise the refusal to return. */
export function secondPrimaryRefusal(
  userType: unknown,
  currentHolders: string[],
): { error: string; code: "PRIMARY_USER_EXISTS" } | null {
  if (userType !== "primary" || currentHolders.length === 0) return null;
  return { error: PRIMARY_USER_EXISTS_MESSAGE, code: "PRIMARY_USER_EXISTS" };
}
